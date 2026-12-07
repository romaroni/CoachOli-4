import Foundation
import Combine
import CoreLocation
import CoreMotion
import UIKit

struct RunCheckpoint: Codable {
    var session: PlannedSession
    var record: RunRecord
}

@MainActor
final class SessionRunner: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum State: Equatable { case idle, preparing, running, paused, finishing, summary }
    @Published private(set) var state: State = .idle
    @Published private(set) var session: PlannedSession?
    @Published private(set) var elapsed = 0.0
    @Published private(set) var blockElapsed = 0.0
    @Published private(set) var distance = 0.0
    @Published private(set) var blockDistance = 0.0
    @Published private(set) var blockIndex = 0
    @Published private(set) var missedGuidance = 0
    @Published var message = "No session scheduled."
    @Published var error: String?
    @Published var summary: RunRecord?
    @Published private(set) var moment: CoachMoment?
    let audio = AudioService()
    private let workout = WorkoutService()
    var heartRateDiagnostic: String { workout.heartRateDiagnostic }
    func requestHealthAccess() async throws {
        guard state == .idle else { return }
        try await workout.requestHealthAccess()
    }
    private let liveActivity = RunLiveActivity()
    private let location = CLLocationManager()
    private let pedometer = CMPedometer()
    private var timeline: SessionTimeline?
    private var timer: Timer?
    private var routeRecorder = GPSRouteRecorder()
    private var pedometerBaseline = 0.0
    private var motionGeneration = UUID()
    private var lastResumeDate = Date()
    private var audioClipsCutOff = 0
    private var elevationGain: Double?
    private var elevationAnchor: Double?
    private var skippedBlocks = 0
    private var startedAt = Date()
    private var recordIdentity = UUID()
    private var heartRateWindows: [RunActiveWindow] = []
    private var heartRateWindowStart: Date?
    private var receivedHeartRate: [RunHeartRateSample] = []
    private var heartRateCaptureEnded = false
    var heartRateRunID: UUID { summary?.id ?? recordIdentity }
    private func currentHeartRateWindows(at now: Date = Date()) -> [RunActiveWindow] {
        var windows = heartRateWindows
        if let start = heartRateWindowStart, now > start { windows.append(RunActiveWindow(start: start, end: now)) }
        return windows
    }
    private func closeHeartRateWindow(at now: Date) {
        guard let start = heartRateWindowStart else { return }
        // Timeline caps automatic completion at the last target boundary; do not include timer overshoot.
        let closedSeconds = heartRateWindows.reduce(0.0) { $0 + $1.end.timeIntervalSince($1.start) }
        let end = min(now, start.addingTimeInterval(max(0, elapsed - closedSeconds)))
        if end > start { heartRateWindows.append(RunActiveWindow(start: start, end: end)) }
        heartRateWindowStart = nil
    }
    @discardableResult
    func receiveHeartRate(_ batch: HeartRateBatch) -> Bool {
        guard batch.valid, batch.runID == heartRateRunID, batch.sessionID == session?.id, state != .idle else { return false }
        if var record = summary {
            record.applyHeartRate(batch); summary = record; checkpoint(); return true
        }
        guard state == .running || state == .paused else { return false }
        receivedHeartRate = HeartRateSeries.merge(receivedHeartRate, batch.samples, windows: currentHeartRateWindows())
        heartRateCaptureEnded = heartRateCaptureEnded || batch.final
        checkpoint(); return true
    }
    private var lastCheckpoint = Date.distantPast
    private let checkpointURL: URL
    private var pendingStart: PlannedSession?
    private var store: AppStore?
    var sessionProgress: Double {
        if summary?.finished == true { return 1 }
        return SessionProgress.fraction(blockCount: session?.blocks.count ?? 0, blockIndex: blockIndex,
            elapsed: blockElapsed, duration: currentBlock?.durationSeconds,
            distance: blockDistance, targetDistance: currentBlock?.distanceMeters)
    }
    var liveActivityStatus: String { liveActivity.status }
    private var activityState: RunActivityAttributes.ContentState {
        RunActivityAttributes.ContentState(phase: state == .paused ? "Paused" : state == .summary ? (summary?.finished == true ? "Complete" : "Ended") : "Running",
            blockTitle: String((currentBlock?.title ?? "Run ended").prefix(100)),
            blockNumber: min(blockIndex + 1, session?.blocks.count ?? 0), blockCount: session?.blocks.count ?? 0,
            progress: sessionProgress, elapsedSeconds: elapsed, distanceMeters: distance, updatedAt: Date())
    }
    var active: Bool { state != .idle && state != .summary }
    var routeSegments: [GPSRouteSegment] { summary?.routeSegments ?? routeRecorder.segments }
    var routeTruncated: Bool { summary?.routeTruncated ?? routeRecorder.truncated }
    var currentBlock: TrainingBlock? {
        guard let session, session.blocks.indices.contains(blockIndex) else { return nil }
        return session.blocks[blockIndex]
    }

    override init() {
        checkpointURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("active-run.json")
        super.init()
        location.delegate = self
        audio.onInterruption = { [weak self] in self?.pause(); self?.message = "Audio interrupted. Tap Resume when ready." }
        workout.onFailure = { [weak self] text in self?.pause(); self?.error = "Workout session error: \(text). End this run and start again." }
        if let bytes = try? Data(contentsOf: checkpointURL),
           let recovered = try? JSONCodec.decoder.decode(RunCheckpoint.self, from: bytes) {
            session = recovered.session
            var record = recovered.record
            record.finished = false
            record.notes = "Recovered after the app closed. Final seconds may be missing. " + record.notes
            summary = record
            recordIdentity = record.id; heartRateWindows = record.heartRateActiveWindows ?? []
            receivedHeartRate = record.heartRateSamples ?? []
            heartRateCaptureEnded = record.heartRateCaptureEnded ?? false
            elapsed = recovered.record.elapsedSeconds; distance = recovered.record.distanceMeters
            blockIndex = min(record.completedBlocks + record.skippedBlocks, recovered.session.blocks.count)
            if let results = record.blocks, results.indices.contains(blockIndex) {
                blockElapsed = results[blockIndex].elapsedSeconds
                blockDistance = results[blockIndex].distanceMeters ?? 0
            }
            state = .summary; message = "Interrupted run recovered. Save or discard below."
        }
    }

    func start(_ planned: PlannedSession, store: AppStore) {
        guard state == .idle else { return }
        do { _ = try PlanEnvelope(schemaVersion: 1, sessions: [planned]).validated() }
        catch { self.error = error.localizedDescription; return }
        let missing = planned.blocks.compactMap(\.audioID).contains { store.audioURL($0).map { !FileManager.default.fileExists(atPath: $0.path) } ?? true }
        guard !missing else { error = "This session references missing audio. Import and assign those clips before starting."; return }
        recordIdentity = UUID(); heartRateWindows = []; heartRateWindowStart = nil
        receivedHeartRate = []; heartRateCaptureEnded = false
        self.store = store; session = planned; pendingStart = planned; state = .preparing
        audio.stop()
        UserDefaults.standard.register(defaults: ["duckMusic": true])
        audio.duckMusic = UserDefaults.standard.bool(forKey: "duckMusic")
        showMoment(.departure, title: planned.title, detail: SessionTargets(blocks: planned.blocks).label, seconds: 3)
        if let id = planned.briefingAudioID, let url = store.audioURL(id) { audio.play(url, purpose: .note) }
        message = CoachCopy.initialCue(planned)
        if planned.environment == .outdoor {
            switch location.authorizationStatus {
            case .notDetermined: message = "Allow location in the permission prompt."; location.requestWhenInUseAuthorization()
            case .authorizedAlways, .authorizedWhenInUse: beginPrepared()
            default: state = .idle; pendingStart = nil; error = "Allow location access in Settings to start an outdoor run."
            }
        } else { beginPrepared() }
    }

    private func beginPrepared() {
        guard let planned = pendingStart, state == .preparing else { return }
        pendingStart = nil
        Task {
            do {
                try await workout.start(environment: planned.environment)
                timeline = SessionTimeline(blocks: planned.blocks)
                startedAt = Date(); heartRateWindowStart = startedAt; lastResumeDate = startedAt; timeline?.resume(at: startedAt)
                elapsed = 0; distance = 0; blockElapsed = 0; blockDistance = 0; blockIndex = 0
                missedGuidance = 0; skippedBlocks = 0; audioClipsCutOff = 0; elevationGain = nil; elevationAnchor = nil; routeRecorder = GPSRouteRecorder(); state = .running
                if planned.environment == .outdoor {
                    location.activityType = .fitness; location.desiredAccuracy = kCLLocationAccuracyBest
                    location.distanceFilter = kCLDistanceFilterNone
                    location.pausesLocationUpdatesAutomatically = false
                    location.allowsBackgroundLocationUpdates = true; location.showsBackgroundLocationIndicator = true
                    location.startUpdatingLocation()
                } else { startPedometer() }
                let clock = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
                    Task { @MainActor in self?.tick() }
                }
                timer = clock; RunLoop.main.add(clock, forMode: .common)
                message = "Running. You can lock your phone."; guidance(); checkpoint()
                liveActivity.start(title: planned.title, state: activityState)
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            } catch { state = .idle; self.error = error.localizedDescription; message = "Couldn’t start. Check the message and try again." }
        }
    }

    private func tick() {
        guard state == .running else { return }
        let change = timeline?.update(at: Date(), distance: distance)
        refresh()
        if change?.changed == true {
            if audio.hasUnfinishedGuidance { audioClipsCutOff += 1 }
            audio.stop()
        }
        if timeline?.finished == true { end(); return }
        if change?.changed == true {
            liveActivity.update(activityState, force: true)
            audio.stop()
            if (change?.lateness ?? 0) <= 2 { guidance() }
            else { missedGuidance += 1; message = "A guidance cue was missed while the app was delayed. Current interval is shown." }
            checkpoint()
        }
        if Date().timeIntervalSince(lastCheckpoint) >= 15 { checkpoint() }
    }
    private func refresh() {
        elapsed = timeline?.elapsed ?? elapsed
        blockElapsed = timeline?.blockElapsed ?? 0
        let previousIndex = blockIndex
        blockIndex = timeline?.index ?? 0
        if state == .running, previousIndex != blockIndex, let session,
           session.blocks.indices.contains(previousIndex), session.blocks.indices.contains(blockIndex) {
            let previous = session.blocks[previousIndex].resolvedPhase
            let phase = session.blocks[blockIndex].resolvedPhase
            if previous != phase {
                let kind: CoachMomentKind = phase == .cooldown ? .recovery : .nextStation
                let phaseBlocks = Array(session.blocks.dropFirst(blockIndex).prefix { $0.resolvedPhase == phase })
                showMoment(kind, title: "Next station: " + phase.title, detail: SessionTargets(blocks: phaseBlocks).label, seconds: 3)
            }
        }
        blockDistance = max(0, distance - (timeline?.blockStartDistance ?? 0))
        if state == .running { liveActivity.update(activityState) }
    }
    private func guidance() {
        guard let block = currentBlock else { return }
        message = block.instruction.isEmpty ? block.title : block.instruction
        if let id = block.audioID, let url = store?.audioURL(id) { audio.play(url) }
    }
    func dismissMoment() { moment = nil }
    private func showMoment(_ kind: CoachMomentKind, title: String, detail: String, seconds: Double) {
        let event = CoachMoment(kind: kind, title: title, detail: detail, expiresAt: Date().addingTimeInterval(seconds))
        moment = event
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1000000000))
            if self?.moment?.id == event.id { self?.moment = nil }
        }
    }
    func replayGuidance() { guard state == .running else { return }; guidance() }
    func pause() {
        guard state == .running else { return }
        dismissMoment()
        let previousIndex = blockIndex
        let pausedAt = Date()
        timeline?.pause(at: pausedAt, distance: distance); refresh()
        closeHeartRateWindow(at: pausedAt); state = .paused; dismissMoment()
        workout.pause(); pedometer.stopUpdates(); motionGeneration = UUID(); location.stopUpdatingLocation(); routeRecorder.breakSegment(); elevationAnchor = nil
        if previousIndex == blockIndex { audio.pauseGuidance() }
        else {
            if audio.hasUnfinishedGuidance { audioClipsCutOff += 1 }
            audio.stop()
        }
        message = "Paused. Tap Resume when ready."; liveActivity.update(activityState, force: true); checkpoint()
    }
    func resume() {
        guard state == .paused else { return }
        lastResumeDate = Date(); heartRateWindowStart = lastResumeDate; timeline?.resume(at: lastResumeDate); workout.resume(); state = .running
        if session?.environment == .outdoor { location.startUpdatingLocation() } else { startPedometer() }
        audio.resumeGuidance()
        liveActivity.update(activityState, force: true)
        message = "Running again. Guidance continues from its paused position."
        checkpoint()
    }
    func skip() {
        guard state == .running else { return }
        tick(); guard state == .running else { return }
        if audio.hasUnfinishedGuidance { audioClipsCutOff += 1 }
        timeline?.skip(distance: distance); skippedBlocks += 1; refresh(); audio.stop()
        liveActivity.update(activityState, force: true)
        if timeline?.finished == true { end() } else { guidance(); checkpoint() }
    }
    func setTreadmillDistance(km: Double) {
        guard session?.environment == .treadmill, state == .running || state == .paused,
              km.isFinite, km >= distance / 1000, km <= 1000 else {
            error = "Enter a total distance at least as large as the current total, up to 1,000 km."; return
        }
        pedometer.stopUpdates()
        // Attribute manual corrections explicitly; never label them as GPS/motion samples.
        timeline?.markDistanceSource("manual_total_correction_interpolated")
        distance = km * 1000
        if state == .running { startPedometer(); tick() }; checkpoint()
    }
    private func startPedometer() {
        guard CMPedometer.isDistanceAvailable() else { message = "Distance unavailable. Enter the treadmill total manually."; return }
        pedometerBaseline = distance
        let generation = UUID(); motionGeneration = generation
        pedometer.startUpdates(from: Date()) { [weak self] data, error in
            let meters = data?.distance?.doubleValue
            let failed = error != nil
            Task { @MainActor in
                guard let self, self.state == .running, self.motionGeneration == generation else { return }
                if let meters { self.timeline?.markDistanceSource("motion_interpolated"); self.distance = max(self.distance, self.pedometerBaseline + meters); self.tick() }
                if failed { self.message = "Motion distance unavailable. Enter the treadmill total manually." }
            }
        }
    }

    func end() {
        guard state == .running || state == .paused else { return }
        if state == .running { _ = timeline?.update(at: Date(), distance: distance); refresh() }
        timer?.invalidate(); timer = nil; location.stopUpdatingLocation(); pedometer.stopUpdates()
        if audio.hasUnfinishedGuidance { audioClipsCutOff += 1 }
        moment = nil
        closeHeartRateWindow(at: Date())
        audio.stop(); workout.stopActivity(); state = .summary
        summary = makeRecord(); liveActivity.end(activityState); checkpoint(); message = "Run ended. Save your summary below."
    }
    var canConfirmCooldownCompletion: Bool {
        guard let record = summary, !record.finished, record.skippedBlocks == 0,
              let session, record.plannedBlocks == session.blocks.count,
              record.completedBlocks == session.blocks.count - 1,
              session.blocks.last?.resolvedActivity == .cooldown else { return false }
        return true
    }
    func confirmCooldownCompletion() {
        guard state == .summary, canConfirmCooldownCompletion else { return }
        summary?.confirmCooldownCompletion(); checkpoint()
        message = "Run marked complete. Measured intervals and cool-down time are unchanged."
    }

    private func makeRecord() -> RunRecord? {
        guard let session else { return nil }
        let results = timeline?.blockResults
        let running = RunningTotals(blocks: results)
        let windows = currentHeartRateWindows()
        let samples = HeartRateSeries.merge([], receivedHeartRate, windows: windows)
        let heart = HeartRateSeries.metrics(samples)
        return RunRecord(id: summary?.id ?? recordIdentity, sessionID: session.id, title: session.title,
            startedAt: startedAt, endedAt: Date(), environment: session.environment,
            elapsedSeconds: elapsed, distanceMeters: distance, completedBlocks: max(0, min(blockIndex, session.blocks.count) - skippedBlocks), skippedBlocks: skippedBlocks,
            plannedBlocks: session.blocks.count, finished: timeline?.finished == true && skippedBlocks == 0,
            effort: 5, notes: "", healthSaved: false,
            routeSegments: session.environment == .outdoor ? routeRecorder.segments : nil,
            routeTruncated: session.environment == .outdoor ? routeRecorder.truncated : nil,
            blocks: results, runBlockDistanceMeters: running.distanceMeters, runBlockElapsedSeconds: running.elapsedSeconds,
            heartRateAverageBPM: heart.average, heartRateMaxBPM: heart.maximum, heartRateStatus: heart.average == nil ? .no_samples : .recorded,
            heartRateSamples: samples, heartRateActiveWindows: windows, heartRateCaptureEnded: heartRateCaptureEnded,
            elevationGainMeters: elevationGain, audioClipsCutOff: audioClipsCutOff)
    }
    private func checkpoint() {
        guard let session, let record = summary ?? makeRecord() else { return }
        do {
            let bytes = try JSONCodec.encoder.encode(RunCheckpoint(session: session, record: record))
            try bytes.write(to: checkpointURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            lastCheckpoint = Date()
        } catch { message = "Couldn’t save recovery checkpoint: \(error.localizedDescription)" }
    }

    func saveSummary(store: AppStore, effort: Int, notes: String, saveHealth: Bool) async {
        guard var record = summary, state == .summary else { return }
        state = .finishing
        record.effort = effort; record.notes = notes
        // Persist locally first. A Health failure must not lose a completed run.
        guard store.update({ next in next.history.removeAll { $0.id == record.id }; next.history.append(record) }) else {
            state = .summary; return
        }
        do {
            try await workout.finish(save: saveHealth, heartRateSamples: record.heartRateSamples ?? [])
            record.healthSaved = saveHealth && timeline != nil && workout.savedWorkoutID != nil
            if record.healthSaved { record.healthWorkoutID = workout.savedWorkoutID }
            if timeline != nil {
                // New samples can arrive while finishWorkout awaits. Preserve them rather than overwriting with the pre-save copy.
                if let current = summary {
                    record.heartRateSamples = current.heartRateSamples
                    record.heartRateAverageBPM = current.heartRateAverageBPM
                    record.heartRateMaxBPM = current.heartRateMaxBPM
                    record.heartRateStatus = current.heartRateStatus
                    record.heartRateCaptureEnded = current.heartRateCaptureEnded
                }
                record.healthHeartRateSampleCount = workout.healthHeartRateSampleCount
                record.heartRateHealthNote = workout.heartRateHealthNote
                if saveHealth, (record.heartRateSamples?.count ?? 0) > workout.healthHeartRateSampleCount {
                    record.heartRateHealthNote = "The app has \(record.heartRateSamples?.count ?? 0) Watch measurements; Health included \(workout.healthHeartRateSampleCount) at Save. Later deliveries are not added retrospectively to Health."
                }
            }
            _ = store.update { next in
                if let i = next.history.firstIndex(where: { $0.id == record.id }) { next.history[i] = record }
            }
        } catch { store.error = "Run saved locally. Health save failed: \(error.localizedDescription)" }
        if let current = summary, let samples = current.heartRateSamples, let sessionID = session?.id {
            record.applyHeartRate(HeartRateBatch(runID: record.id, sessionID: sessionID, samples: [], final: current.heartRateCaptureEnded ?? false))
            // applyHeartRate is bounded per transfer; merge the complete current series locally.
            record.heartRateSamples = HeartRateSeries.merge(record.heartRateSamples ?? [], samples, windows: record.heartRateActiveWindows ?? [])
            let metrics = HeartRateSeries.metrics(record.heartRateSamples ?? [])
            record.heartRateAverageBPM = metrics.average; record.heartRateMaxBPM = metrics.maximum
            record.heartRateStatus = metrics.average == nil ? .no_samples : .recorded
            _ = store.update { data in
                if let index = data.history.firstIndex(where: { $0.id == record.id }) { data.history[index] = record }
            }
        }
        clear(); store.notice = "Run saved"
    }
    func discard() async {
        guard state == .summary else { return }; state = .finishing
        do { try await workout.finish(save: false) } catch { self.error = error.localizedDescription }
        clear()
    }
    private func clear() {
        try? FileManager.default.removeItem(at: checkpointURL)
        moment = nil
        heartRateWindowStart = nil; heartRateWindows = []; receivedHeartRate = []; heartRateCaptureEnded = false
        summary = nil; session = nil; timeline = nil; state = .idle; elapsed = 0; distance = 0
        routeRecorder = GPSRouteRecorder()
        message = CoachCopy.initialCue(nil)
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard self.state == .preparing, self.pendingStart != nil else { return }
            switch self.location.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways: self.beginPrepared()
            case .denied, .restricted: self.state = .idle; self.pendingStart = nil; self.error = "Location permission was denied."
            default: break
            }
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            guard self.state == .running else { return }
            for fix in locations.sorted(by: { $0.timestamp < $1.timestamp }) where fix.timestamp >= self.lastResumeDate {
                let point = GPSRoutePoint(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude,
                                          timestamp: fix.timestamp, horizontalAccuracy: fix.horizontalAccuracy)
                if let previous = self.routeRecorder.segments.last?.points.last,
                   fix.timestamp.timeIntervalSince(previous.timestamp) > 20 { self.elevationAnchor = nil }
                if let delta = self.routeRecorder.append(point, now: Date()) {
                    self.timeline?.markDistanceSource("gps_interpolated")
                    self.distance += delta
                    if fix.verticalAccuracy >= 0 && fix.verticalAccuracy <= 10 && fix.altitude.isFinite {
                        if let anchor = self.elevationAnchor {
                            let change = fix.altitude - anchor
                            if abs(change) >= 3 {
                                if change > 0 { self.elevationGain = (self.elevationGain ?? 0) + change }
                                self.elevationAnchor = fix.altitude
                            }
                        } else { self.elevationAnchor = fix.altitude; self.elevationGain = self.elevationGain ?? 0 }
                    } else { self.elevationAnchor = nil }
                }
            }
            self.tick()
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let denied = (error as? CLError)?.code == .denied
        Task { @MainActor in
            if denied { self.pause(); self.error = "Location access was revoked. Restore access or end this run." }
            else { self.message = "Waiting for GPS. Time intervals continue; distance may be incomplete." }
        }
    }
}
