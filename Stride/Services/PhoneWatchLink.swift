import Foundation
import Combine
import UIKit
import WatchConnectivity

extension Notification.Name { static let strideOpenRun = Notification.Name("StrideOpenRun") }

@MainActor
final class PhoneWatchLink: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var status = "Apple Watch connection starting…"
    private let runner: SessionRunner
    private let store: AppStore
    private let phoneEpoch = UUID()
    private var sequence = 0
    private var runID: UUID?
    private var subscriptions = Set<AnyCancellable>()
    private var lastPush = Date.distantPast
    private var lastContext = Date.distantPast
    private var ledger = WatchRequestLedger()
    private var processing = Set<UUID>()

    init(store: AppStore, runner: SessionRunner) {
        self.store = store; self.runner = runner
        super.init()
        guard WCSession.isSupported() else { status = "Apple Watch is not supported on this device"; return }
        WCSession.default.delegate = self; WCSession.default.activate()
        runner.objectWillChange.sink { [weak self] _ in
            Task { @MainActor in self?.publish() }
        }.store(in: &subscriptions)
        runner.$state.dropFirst().sink { [weak self] _ in
            Task { @MainActor in self?.publish(force: true) }
        }.store(in: &subscriptions)
        store.objectWillChange.sink { [weak self] _ in
            Task { @MainActor in self?.publish(force: true) }
        }.store(in: &subscriptions)
        for name in [UIApplication.didBecomeActiveNotification, UIApplication.didEnterBackgroundNotification] {
            NotificationCenter.default.publisher(for: name).sink { [weak self] _ in
                Task { @MainActor in self?.publish(force: true) }
            }.store(in: &subscriptions)
        }
    }

    private var nextSession: PlannedSession? {
        return RunPresentation.scheduled(sessions: store.data.sessions, history: store.data.history, reported: store.data.reportedHistory ?? [])
            .filter { $0.scheduledDate >= Calendar.current.startOfDay(for: Date()) }
            .sorted { $0.intendedStartDate < $1.intendedStartDate }.first
    }

    private func snapshot() -> WatchRunSnapshot {
        if runner.state == .idle { runID = nil }
        else { runID = runner.heartRateRunID }
        sequence += 1
        let planned = runner.state == .idle ? nextSession : runner.session
        let block = runner.currentBlock
        let phase = runner.state.watchPhase
        let displayMessage: String
        if runner.state == .idle { displayMessage = CoachCopy.idle(planned) }
        else if let record = runner.summary { displayMessage = CoachCopyRotation.headline(record, watch: true) }
        else { displayMessage = runner.message }
        return WatchRunSnapshot(phoneEpoch: phoneEpoch, sequence: sequence, updatedAt: Date(), runID: runID,
            phase: phase, phoneInForeground: UIApplication.shared.applicationState == .active,
            sessionID: planned?.id, title: String((planned?.title ?? "No session planned").prefix(120)),
            environment: planned?.environment.rawValue ?? "outdoor", blockID: block?.id,
            blockTitle: String((block?.title ?? "").prefix(120)), blockNumber: runner.blockIndex + 1,
            blockCount: planned?.blocks.count ?? 0,
            elapsed: runner.summary?.elapsedSeconds ?? runner.elapsed,
            distance: runner.summary?.distanceMeters ?? runner.distance,
            remainingSeconds: block?.durationSeconds.map { max(0, $0 - runner.blockElapsed) },
            blockDistance: runner.blockDistance, targetDistance: block?.distanceMeters,
            hasGuidance: block?.audioID != nil, completed: runner.summary?.finished ?? false,
            message: String((runner.error ?? displayMessage).prefix(500)),
            notes: String((runner.summary?.notes ?? "").prefix(1000)), sessionProgress: runner.state == .idle ? nil : runner.sessionProgress)
    }

    private func updateStatus() {
        let session = WCSession.default
        if session.activationState != .activated { status = "Connecting Apple Watch…" }
        else if !session.isPaired { status = "Pair your Apple Watch with this iPhone" }
        else if !session.isWatchAppInstalled { status = "Install Coach Oli on your Apple Watch" }
        else { status = session.isReachable ? "Apple Watch connected" : "Watch installed · open Coach Oli on your Watch" }
    }

    private func publish(force: Bool = false) {
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        updateStatus()
        // Avoid known WatchAppNotInstalled errors while installation is unresolved.
        guard session.isPaired, session.isWatchAppInstalled else { return }
        let now = Date()
        guard force || now.timeIntervalSince(lastPush) >= 1 else { return }
        lastPush = now
        guard let data = try? WatchWire.encoder.encode(snapshot()) else { return }
        if force || now.timeIntervalSince(lastContext) >= 15 {
            do { try session.updateApplicationContext(["snapshot": data]); lastContext = now }
            catch { status = "Watch update failed. Open Coach Oli on both devices." }
        }
        if session.isReachable {
            session.sendMessage(["snapshot": data], replyHandler: nil) { _ in }
        }
    }

    private func handle(_ request: WatchRequest) async -> WatchReply {
        let before = snapshot()
        func reply(_ accepted: Bool, _ message: String) -> WatchReply {
            WatchReply(requestID: request.id, accepted: accepted, message: message, snapshot: snapshot())
        }
        if let cached = ledger.receipt(for: request.id) { return reply(cached.accepted, "Already handled. \(cached.message)") }
        if processing.contains(request.id) { return reply(false, "This request is already being processed. Refresh to check its result.") }
        if let rejection = WatchCommandGate.rejection(request, snapshot: before, now: Date()) { return reply(false, rejection) }
        processing.insert(request.id)
        var accepted = true
        var message = "Updated"
        switch request.action {
        case .refresh: message = "Up to date"
        case .start:
            if let planned = nextSession {
                runner.start(planned, store: store)
                accepted = runner.state != .idle
                message = accepted ? "Starting on iPhone. Approve any permission prompts there." : runner.error ?? "Couldn’t start this run."
                NotificationCenter.default.post(name: .strideOpenRun, object: nil)
            } else { accepted = false; message = "Import or create a session on your iPhone first." }
        case .pause: runner.pause(); message = "Run paused"
        case .resume: runner.resume(); message = "Run resumed"
        case .replay: runner.replayGuidance(); message = "Guidance replay requested on iPhone"
        case .skip: runner.skip(); message = "Moved to the next interval"
        case .end:
            runner.end(); message = "Run ended. Review and save your summary."
            NotificationCenter.default.post(name: .strideOpenRun, object: nil)
        case .save:
            let recordID = runner.summary?.id
            await runner.saveSummary(store: store, effort: request.effort ?? 5,
                                     notes: request.notes ?? runner.summary?.notes ?? "", saveHealth: request.saveHealth ?? false)
            accepted = runner.state == .idle
            message = accepted ? "Run saved on iPhone" : store.error ?? "Couldn’t save. Review the summary on iPhone."
            if accepted, request.saveHealth == true,
               store.data.history.first(where: { $0.id == recordID })?.healthSaved != true {
                message = "Run saved locally. The Health copy was unavailable; check your iPhone."
            }
        }
        processing.remove(request.id)
        if request.action != .refresh {
            ledger.remember(id: request.id, accepted: accepted, message: message)
        }
        publish(force: true)
        return reply(accepted, message)
    }

    private func receiveHeartRate(_ dictionary: [String: Any]) {
        guard let data = dictionary["heartRateBatch"] as? Data, data.count <= 64000,
              let batch = try? WatchWire.decoder.decode(HeartRateBatch.self, from: data), batch.valid else { return }
        if runner.receiveHeartRate(batch) { return }
        guard let index = store.data.history.firstIndex(where: { $0.id == batch.runID && $0.sessionID == batch.sessionID }) else { return }
        _ = store.update { data in data.history[index].applyHeartRate(batch) }
    }
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        Task { @MainActor in self.receiveHeartRate(userInfo) }
    }
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in self.receiveHeartRate(message) }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let description = error?.localizedDescription
        Task { @MainActor in
            if let description { self.status = "Watch connection failed: \(description)" }
            else { self.publish(force: true) }
        }
    }
    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in self.publish(force: true) }
    }
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in self.publish(force: true) }
    }
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    nonisolated func session(_ session: WCSession, didReceiveMessageData messageData: Data, replyHandler: @escaping (Data) -> Void) {
        guard messageData.count <= 16384, let request = try? WatchWire.decoder.decode(WatchRequest.self, from: messageData) else {
            replyHandler(Data()); return
        }
        Task { @MainActor in
            let response = await self.handle(request)
            replyHandler((try? WatchWire.encoder.encode(response)) ?? Data())
        }
    }
}

private extension SessionRunner.State {
    var watchPhase: WatchRunPhase {
        switch self {
        case .idle: return .idle
        case .preparing: return .preparing
        case .running: return .running
        case .paused: return .paused
        case .summary: return .summary
        case .finishing: return .finishing
        }
    }
}
