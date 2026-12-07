import Foundation
import Combine
import WatchConnectivity
import WatchKit

@MainActor
final class WatchLinkClient: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchLinkClient()
    let heartRate = WatchHeartRateMonitor()
    @Published private(set) var snapshot: WatchRunSnapshot?
    @Published private(set) var reachable = false
    @Published private(set) var ready = false
    @Published private(set) var busy = false
    @Published private(set) var refreshing = false
    @Published var feedback = "Open Coach Oli on your iPhone."
    @Published var error: String?
    private var active = false
    private var poller: Timer?
    private var pendingID: UUID?
    private var refreshID: UUID?
    private var contentObservation: NSKeyValueObservation?

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: "lastPhoneSnapshot"),
           let cached = try? WatchWire.decoder.decode(WatchRunSnapshot.self, from: data), cached.schemaVersion == 1 {
            snapshot = cached
        }
        guard WCSession.isSupported() else { feedback = "Watch Connectivity is unavailable."; return }
        WCSession.default.delegate = self; WCSession.default.activate()
        contentObservation = WCSession.default.observe(\.hasContentPending, options: [.initial, .new]) { _, _ in
            Task { @MainActor in WatchBackgroundTasks.drain() }
        }
    }

    func setActive(_ value: Bool) {
        active = value
        if let snapshot { heartRate.sync(snapshot, allowStart: value) }
        if value {
            WatchHeartRateOutbox.shared.flush()
            refresh()
            if poller == nil {
                poller = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
                    Task { @MainActor in self?.refresh(silent: true) }
                }
            }
        } else { poller?.invalidate(); poller = nil }
    }

    func refresh(silent: Bool = false) {
        WatchHeartRateOutbox.shared.flush()
        guard active, !refreshing, !busy else { return }
        reachable = WCSession.default.isReachable
        guard ready, WCSession.default.isReachable else {
            reachable = WCSession.default.isReachable
            if !silent { feedback = ready ? "Keep your iPhone nearby and open Coach Oli." : "Connecting to iPhone…" }
            return
        }
        let request = WatchRequest(issuedAt: Date(), action: .refresh)
        refreshing = true; refreshID = request.id
        transmit(request, silent: silent)
    }

    func perform(_ action: WatchAction, effort: Int? = nil, notes: String? = nil, saveHealth: Bool? = nil,
                 expectedRunID: UUID? = nil, expectedBlockID: UUID? = nil, expectedSessionID: UUID? = nil) {
        guard !busy, ready, reachable, let snapshot, snapshot.isFresh(at: Date()) else {
            error = "The iPhone connection is not current. Tap Refresh before trying again."; return
        }
        let request = WatchRequest(issuedAt: Date(), action: action, phoneEpoch: snapshot.phoneEpoch,
            runID: expectedRunID ?? snapshot.runID, sessionID: expectedSessionID ?? snapshot.sessionID,
            blockID: expectedBlockID ?? snapshot.blockID,
            effort: effort, notes: notes, saveHealth: saveHealth)
        if let rejection = WatchCommandGate.rejection(request, snapshot: snapshot, now: Date()) { error = rejection; return }
        pendingID = request.id; busy = true; feedback = "Sending to iPhone…"
        transmit(request, silent: false)
    }

    private func transmit(_ request: WatchRequest, silent: Bool) {
        guard let data = try? WatchWire.encoder.encode(request), data.count <= 16384 else {
            finishRequest(request, problem: "This request is too large. Shorten the notes.", silent: silent); return
        }
        let timeout = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 10_000_000_000) } catch { return }
            guard let self, self.pendingID == request.id || self.refreshID == request.id else { return }
            self.finishRequest(request, problem: "No confirmation from iPhone. Refresh to check whether the action happened.", silent: silent)
        }
        WCSession.default.sendMessageData(data, replyHandler: { [weak self] response in
            timeout.cancel()
            Task { @MainActor in
                guard let self else { return }
                guard let reply = try? WatchWire.decoder.decode(WatchReply.self, from: response), reply.requestID == request.id else {
                    self.finishRequest(request, problem: "Couldn’t read the iPhone response. Update Coach Oli on both devices.", silent: silent); return
                }
                let current = self.pendingID == request.id || self.refreshID == request.id
                self.accept(reply.snapshot, authoritative: true)
                self.finishRequest(request, problem: reply.accepted ? nil : reply.message, silent: silent)
                if current, reply.accepted, !silent {
                    self.feedback = reply.message
                    if request.action != .refresh { WKInterfaceDevice.current().play(.click) }
                } else if current, reply.accepted, !self.busy {
                    self.feedback = "iPhone connected"
                }
            }
        }, errorHandler: { [weak self] failure in
            timeout.cancel()
            let text = failure.localizedDescription
            Task { @MainActor in self?.finishRequest(request, problem: "iPhone request failed: \(text)", silent: silent) }
        })
    }

    private func finishRequest(_ request: WatchRequest, problem: String?, silent: Bool) {
        guard pendingID == request.id || refreshID == request.id else { return }
        if pendingID == request.id { pendingID = nil; busy = false }
        if refreshID == request.id { refreshID = nil; refreshing = false }
        if let problem {
            feedback = problem
            if !silent, request.action != .refresh { error = problem; WKInterfaceDevice.current().play(.failure) }
        }
    }

    private func accept(_ value: WatchRunSnapshot, authoritative: Bool = false) {
        guard value.schemaVersion == 1, value.elapsed.isFinite, value.distance.isFinite,
              value.elapsed >= 0, value.distance >= 0,
              value.sessionProgress.map({ $0.isFinite && (0...1).contains($0) }) ?? true else { return }
        if let previous = snapshot {
            if previous.phoneEpoch == value.phoneEpoch, value.sequence <= previous.sequence { return }
            if !authoritative, previous.phoneEpoch != value.phoneEpoch, value.updatedAt < previous.updatedAt { return }
            if active, value.isFresh(at: Date()), previous.runID == value.runID, value.runID != nil {
                if previous.phase != .summary, value.phase == .summary { WKInterfaceDevice.current().play(.success) }
                else if previous.blockID != value.blockID, value.phase == .running { WKInterfaceDevice.current().play(.click) }
            }
        }
        snapshot = value
        heartRate.sync(value, allowStart: active)
        if let data = try? WatchWire.encoder.encode(value) { UserDefaults.standard.set(data, forKey: "lastPhoneSnapshot") }
    }

    private func receive(_ dictionary: [String: Any]) {
        guard let data = dictionary["snapshot"] as? Data, data.count <= 16384,
              let value = try? WatchWire.decoder.decode(WatchRunSnapshot.self, from: data) else { return }
        accept(value)
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let description = error?.localizedDescription
        Task { @MainActor in
            self.ready = activationState == .activated; self.reachable = session.isReachable
            if let description { self.feedback = "Watch connection failed: \(description)"; WatchBackgroundTasks.drain(force: true) }
            else {
                WatchHeartRateOutbox.shared.flush()
                self.receive(session.receivedApplicationContext)
                WatchBackgroundTasks.drain()
                if self.active { self.refresh() }
            }
        }
    }
    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in WatchHeartRateOutbox.shared.flush(); self.reachable = session.isReachable; if self.active { self.refresh(silent: true) } }
    }
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in self.receive(applicationContext); WatchBackgroundTasks.drain() }
    }
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in self.receive(message) }
    }
    nonisolated func session(_ session: WCSession, didFinish userInfoTransfer: WCSessionUserInfoTransfer, error: Error?) {
        guard error != nil, let data = userInfoTransfer.userInfo["heartRateBatch"] as? Data,
              let batch = try? WatchWire.decoder.decode(HeartRateBatch.self, from: data) else { return }
        Task { @MainActor in WatchHeartRateOutbox.shared.retry(batch) }
    }

}
