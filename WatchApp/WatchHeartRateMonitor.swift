import Foundation
import Combine
import HealthKit

/// A sensor-only Watch workout. The phone still owns intervals/audio and the saved run.
/// This builder is always discarded, so it cannot create a second saved Health workout.
@MainActor
final class WatchHeartRateMonitor: NSObject, ObservableObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    @Published private(set) var bpm: Double?
    @Published private(set) var sampledAt: Date?
    @Published private(set) var status = "Heart rate starts with your run"
    private let health = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var identity: String?
    private var attemptedIdentity: String?
    private var generation = UUID()
    private var starting = false
    private var desiredPaused = false
    private var lastPhoneUpdate = Date.distantPast
    private var watchdog: Timer?
    private var captureRunID: UUID?
    private var captureSessionID: UUID?
    private var lastMeasurementDate: Date?

    func currentBPM(at now: Date) -> Double? {
        guard let bpm, let sampledAt else { return nil }
        return WatchHeartRateValue(bpm: bpm, sampledAt: sampledAt).currentBPM(at: now)
    }
    func sync(_ snapshot: WatchRunSnapshot, allowStart: Bool) {
        guard snapshot.phase == .running || snapshot.phase == .paused,
              let run = snapshot.runID, snapshot.isFresh(at: Date()) else {
            if snapshot.phase != .running && snapshot.phase != .paused { stop() }
            return
        }
        lastPhoneUpdate = snapshot.updatedAt
        let key = snapshot.phoneEpoch.uuidString + run.uuidString
        desiredPaused = snapshot.phase == .paused
        if identity != key {
            stop(); identity = key
            captureRunID = run; captureSessionID = snapshot.sessionID; lastMeasurementDate = nil
            // stop clears the clock; this is the first heartbeat for this run.
            lastPhoneUpdate = snapshot.updatedAt
        }
        if let session {
            if desiredPaused && session.state == .running { session.pause() }
            else if !desiredPaused && session.state == .paused { session.resume() }
            return
        }
        guard allowStart, !starting, attemptedIdentity != key else { return }
        attemptedIdentity = key; starting = true; status = "Allow Health access on your Watch"
        let token = generation
        Task { [self] in
            do {
                guard HKHealthStore.isHealthDataAvailable() else { throw SensorError.unavailable }
                let heartRate = HKQuantityType.quantityType(forIdentifier: .heartRate)!
                try await health.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [heartRate])
                guard token == generation else { return }
                guard health.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else { throw SensorError.permission }
                let configuration = HKWorkoutConfiguration()
                configuration.activityType = .running
                configuration.locationType = snapshot.environment == "treadmill" ? .indoor : .outdoor
                let workout = try HKWorkoutSession(healthStore: health, configuration: configuration)
                let liveBuilder = workout.associatedWorkoutBuilder()
                session = workout; builder = liveBuilder
                workout.delegate = self; liveBuilder.delegate = self
                let source = HKLiveWorkoutDataSource(healthStore: health, workoutConfiguration: configuration)
                liveBuilder.dataSource = source
                workout.startActivity(with: Date())
                try await liveBuilder.beginCollection(at: workout.startDate ?? Date())
                guard token == generation else { return }
                starting = false
                if desiredPaused { workout.pause() }
                status = "Waiting for heart-rate reading"
                watchdog = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        if Date().timeIntervalSince(self.lastPhoneUpdate) > 60 {
                            self.stop(); self.status = "Sensor stopped: reconnect iPhone"
                        }
                    }
                }
            } catch {
                guard token == generation else { return }
                session?.end(); builder?.discardWorkout(); session = nil; builder = nil
                starting = false; bpm = nil; sampledAt = nil
                status = "Heart rate unavailable: \(error.localizedDescription)"
            }
        }
    }
    func retry(_ snapshot: WatchRunSnapshot) {
        stop(); sync(snapshot, allowStart: true)
    }
    private func stop() {
        if let run = captureRunID, let session = captureSessionID {
            WatchHeartRateOutbox.shared.record(runID: run, sessionID: session, final: true)
        }
        captureRunID = nil; captureSessionID = nil; lastMeasurementDate = nil
        generation = UUID(); starting = false; watchdog?.invalidate(); watchdog = nil
        session?.end(); builder?.discardWorkout(); session = nil; builder = nil
        identity = nil; attemptedIdentity = nil; bpm = nil; sampledAt = nil
        lastPhoneUpdate = .distantPast
        status = "Heart rate starts with your run"
    }
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        Task { @MainActor in
            guard self.session === workoutSession else { return }
            if toState == .ended {
                self.builder?.discardWorkout(); self.builder = nil; self.session = nil
                self.watchdog?.invalidate(); self.watchdog = nil
                self.bpm = nil; self.sampledAt = nil; self.status = "Sensor stopped; retry from Controls"
            }
        }
    }
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor in
            guard self.session === workoutSession else { return }
            self.session?.end(); self.builder?.discardWorkout(); self.session = nil; self.builder = nil
            self.watchdog?.invalidate(); self.watchdog = nil
            self.bpm = nil; self.sampledAt = nil
            self.status = "Heart rate unavailable: \(message)"
        }
    }
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        Task { @MainActor in
            guard self.builder === workoutBuilder else { return }
            let type = HKQuantityType.quantityType(forIdentifier: .heartRate)!
            guard let statistics = workoutBuilder.statistics(for: type),
                  let quantity = statistics.mostRecentQuantity(),
                  let date = statistics.mostRecentQuantityDateInterval()?.end else { return }
            let value = quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
            guard value.isFinite, value >= 20, value <= 300 else { return }
            // Capture the actual HealthKit quantity at its measurement timestamp, independently of UI refresh.
            // Only one most-recent quantity is available per builder callback: coverage can be partial.
            if !self.desiredPaused, let run = self.captureRunID, let session = self.captureSessionID,
               self.lastMeasurementDate != date {
                self.lastMeasurementDate = date
                let measurement = RunHeartRateSample(id: UUID(), date: date, bpm: value)
                let stored = WatchHeartRateOutbox.shared.record(runID: run, sessionID: session, sample: measurement)
                self.status = stored ? "Live heart rate from Apple Watch" : "Live HR; transfer storage unavailable"
            }
            self.bpm = value; self.sampledAt = date
        }
    }
    private enum SensorError: LocalizedError {
        case unavailable, permission
        var errorDescription: String? {
            self == .unavailable ? "HealthKit is unavailable" : "Allow workout and heart-rate access in Health settings"
        }
    }
}
