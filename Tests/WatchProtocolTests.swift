import XCTest
@testable import StrideCore

final class WatchProtocolTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1000)
    private let epoch = UUID()
    private let run = UUID()
    private let session = UUID()
    private let block = UUID()

    private func snapshot(_ phase: WatchRunPhase = .running, foreground: Bool = true) -> WatchRunSnapshot {
        WatchRunSnapshot(phoneEpoch: epoch, sequence: 4, updatedAt: now, runID: phase == .idle ? nil : run,
            phase: phase, phoneInForeground: foreground, sessionID: session, title: "Run", environment: "outdoor",
            blockID: block, blockTitle: "Easy run", blockNumber: 1, blockCount: 3, elapsed: 100,
            distance: 200, remainingSeconds: 30, blockDistance: 200, targetDistance: nil,
            hasGuidance: true, completed: false, message: "Keep going", notes: "")
    }
    private func request(_ action: WatchAction) -> WatchRequest {
        WatchRequest(issuedAt: now, action: action, phoneEpoch: epoch, runID: run, sessionID: session, blockID: block)
    }
    func testPauseAndResumeRequireActualPhoneState() {
        XCTAssertNil(WatchCommandGate.rejection(request(.pause), snapshot: snapshot(), now: now))
        XCTAssertNotNil(WatchCommandGate.rejection(request(.resume), snapshot: snapshot(), now: now))
        XCTAssertNil(WatchCommandGate.rejection(request(.resume), snapshot: snapshot(.paused), now: now))
    }
    func testOldRunCannotEndNewRun() {
        var stale = request(.end); stale.runID = UUID()
        XCTAssertNotNil(WatchCommandGate.rejection(stale, snapshot: snapshot(), now: now))
    }
    func testPhoneRestartRejectsOldEpoch() {
        var stale = request(.pause); stale.phoneEpoch = UUID()
        XCTAssertNotNil(WatchCommandGate.rejection(stale, snapshot: snapshot(), now: now))
    }
    func testExpiredAndFutureCommandsAreRejected() {
        var stale = request(.pause); stale.issuedAt = now.addingTimeInterval(-16)
        XCTAssertNotNil(WatchCommandGate.rejection(stale, snapshot: snapshot(), now: now))
        stale.issuedAt = now.addingTimeInterval(6)
        XCTAssertNotNil(WatchCommandGate.rejection(stale, snapshot: snapshot(), now: now))
    }
    func testSkipAndReplayBindToOriginalInterval() {
        var stale = request(.skip); stale.blockID = UUID()
        XCTAssertNotNil(WatchCommandGate.rejection(stale, snapshot: snapshot(), now: now))
        stale.action = .replay
        XCTAssertNotNil(WatchCommandGate.rejection(stale, snapshot: snapshot(), now: now))
    }
    func testStartRequiresForegroundAndSamePlan() {
        XCTAssertNil(WatchCommandGate.rejection(request(.start), snapshot: snapshot(.idle), now: now))
        XCTAssertNotNil(WatchCommandGate.rejection(request(.start), snapshot: snapshot(.idle, foreground: false), now: now))
        var changed = request(.start); changed.sessionID = UUID()
        XCTAssertNotNil(WatchCommandGate.rejection(changed, snapshot: snapshot(.idle), now: now))
    }
    func testSaveRequiresSummaryAndValidEffort() {
        var save = request(.save); save.effort = 5
        XCTAssertNil(WatchCommandGate.rejection(save, snapshot: snapshot(.summary), now: now))
        XCTAssertNotNil(WatchCommandGate.rejection(save, snapshot: snapshot(), now: now))
        save.effort = 11
        XCTAssertNotNil(WatchCommandGate.rejection(save, snapshot: snapshot(.summary), now: now))
    }
    func testRefreshBootstrapsWithoutKnownPhoneEpoch() {
        let refresh = WatchRequest(issuedAt: now, action: .refresh)
        XCTAssertNil(WatchCommandGate.rejection(refresh, snapshot: snapshot(), now: now))
    }
    func testStaleSnapshotDisablesLiveControls() {
        XCTAssertTrue(snapshot().isFresh(at: now.addingTimeInterval(9)))
        XCTAssertFalse(snapshot().isFresh(at: now.addingTimeInterval(11)))
        XCTAssertFalse(snapshot().isFresh(at: now.addingTimeInterval(-6)))
    }
    func testWireRoundTripPreservesRunAndTiming() throws {
        let encoded = try WatchWire.encoder.encode(snapshot())
        let result = try WatchWire.decoder.decode(WatchRunSnapshot.self, from: encoded)
        XCTAssertEqual(result.runID, run); XCTAssertEqual(result.blockID, block)
        XCTAssertEqual(result.updatedAt, now); XCTAssertEqual(result.remainingSeconds, 30)
    }
    func testDuplicateRequestReceiptCannotBeOverwritten() {
        var ledger = WatchRequestLedger(); let id = UUID()
        ledger.remember(id: id, accepted: true, message: "Paused")
        ledger.remember(id: id, accepted: false, message: "Different result")
        XCTAssertEqual(ledger.receipt(for: id), WatchReceipt(accepted: true, message: "Paused"))
    }
    func testReceiptCacheIsBounded() {
        var ledger = WatchRequestLedger(); let first = UUID()
        ledger.remember(id: first, accepted: true, message: "First")
        for _ in 0..<64 { ledger.remember(id: UUID(), accepted: true, message: "Later") }
        XCTAssertNil(ledger.receipt(for: first))
    }

    func testProgressSnapshotRoundTripAndLegacyCompatibility() throws {
        var updated = snapshot()
        updated.sessionProgress = 0.625
        let data = try WatchWire.encoder.encode(updated)
        XCTAssertEqual(try WatchWire.decoder.decode(WatchRunSnapshot.self, from: data).sessionProgress, 0.625)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "sessionProgress")
        let legacy = try WatchWire.decoder.decode(WatchRunSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertNil(legacy.sessionProgress)
        XCTAssertEqual(legacy.blockNumber, updated.blockNumber)
    }
    func testLiveHeartRateRequiresFreshPlausibleSample() {
        XCTAssertEqual(WatchHeartRateValue(bpm: 145, sampledAt: now).currentBPM(at: now), 145)
        XCTAssertNil(WatchHeartRateValue(bpm: 145, sampledAt: now.addingTimeInterval(-16)).currentBPM(at: now))
        XCTAssertNil(WatchHeartRateValue(bpm: 145, sampledAt: now.addingTimeInterval(6)).currentBPM(at: now))
        XCTAssertNil(WatchHeartRateValue(bpm: .nan, sampledAt: now).currentBPM(at: now))
        XCTAssertNil(WatchHeartRateValue(bpm: 0, sampledAt: now).currentBPM(at: now))
    }
}
