import Foundation
import WatchConnectivity

/// Persistent unsent measurements plus WCSession's durable delivery queue.
/// Immediate delivery is only a fast path; duplicate batch/sample delivery is expected.
@MainActor
final class WatchHeartRateOutbox {
    static let shared = WatchHeartRateOutbox()
    private var pending: [HeartRateBatch] = []
    private var lastFlush = Date.distantPast
    private let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("heart-rate-outbox.json")
    private init() {
        if let data = try? Data(contentsOf: url), let batches = try? WatchWire.decoder.decode([HeartRateBatch].self, from: data) {
            pending = batches.filter(\.valid)
        }
    }
    @discardableResult
    func record(runID: UUID, sessionID: UUID, sample: RunHeartRateSample? = nil, final: Bool = false) -> Bool {
        if let sample, !sample.valid { return false }
        if !final, let sample, let index = pending.indices.last,
           pending[index].runID == runID, pending[index].sessionID == sessionID,
           !pending[index].final, pending[index].samples.count < 100 {
            pending[index].samples.append(sample)
        } else {
            pending.append(HeartRateBatch(runID: runID, sessionID: sessionID, samples: sample.map { [$0] } ?? [], final: final))
        }
        guard persist() else { return false }
        if final || Date().timeIntervalSince(lastFlush) >= 15 || pending.last?.samples.count == 100 { flush() }
        return true
    }
    func retry(_ batch: HeartRateBatch) {
        guard batch.valid, !pending.contains(where: { $0.id == batch.id }) else { return }
        pending.append(batch); _ = persist()
    }
    func flush() {
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        while !pending.isEmpty, session.outstandingUserInfoTransfers.count < 1000 {
            guard let data = try? WatchWire.encoder.encode(pending[0]), data.count <= 64000 else { return }
            let packet: [String: Any] = ["heartRateBatch": data]
            session.transferUserInfo(packet)
            if session.isReachable { session.sendMessage(packet, replyHandler: nil, errorHandler: { _ in }) }
            pending.removeFirst()
            if !persist() { return } // A crash can replay; the phone deduplicates by sample ID/date.
        }
        lastFlush = Date()
    }
    private func persist() -> Bool {
        do {
            let data = try WatchWire.encoder.encode(pending)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]); return true
        } catch { return false }
    }
}
