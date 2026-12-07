import XCTest
@testable import StrideCore

final class HeartRateStatusTests: XCTestCase {
    private func record() -> RunRecord {
        RunRecord(id: UUID(), sessionID: UUID(), title: "Run", startedAt: Date(), endedAt: Date(), environment: .outdoor,
                  elapsedSeconds: 60, distanceMeters: 100, completedBlocks: 1, skippedBlocks: 0, plannedBlocks: 1,
                  finished: true, effort: 5, notes: "", healthSaved: true)
    }
    func testLegacyNullsRemainNullAndReasonIsNotInvented() throws {
        let original = record()
        let data = try JSONCodec.encoder.encode(original)
        let decoded = try JSONCodec.decoder.decode(RunRecord.self, from: data)
        XCTAssertNil(decoded.heartRateStatus)
        XCTAssertEqual(decoded.resolvedHeartRateStatus, .not_recorded)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONCodec.encoder.encode(CoachingRunExport(record: decoded))) as? [String: Any])
        XCTAssertTrue(object["heartRateAverageBPM"] is NSNull)
        XCTAssertTrue(object["heartRateMaxBPM"] is NSNull)
        XCTAssertEqual(object["heartRateStatus"] as? String, "not_recorded")
    }
    func testKnownAbsenceIsNoSamplesNotPermissionDenied() throws {
        var run = record(); run.heartRateStatus = .no_samples
        XCTAssertEqual(run.resolvedHeartRateStatus, .no_samples)
        let decoded = try JSONCodec.decoder.decode(RunRecord.self, from: JSONCodec.encoder.encode(run))
        XCTAssertEqual(decoded.heartRateStatus, .no_samples)
        XCTAssertNil(decoded.heartRateAverageBPM)
    }
    func testRecordedRequiresRealValuesAndNeverUsesZero() {
        var run = record(); run.heartRateStatus = .recorded
        XCTAssertEqual(run.resolvedHeartRateStatus, .no_samples)
        run.heartRateAverageBPM = 0; run.heartRateMaxBPM = .nan
        XCTAssertEqual(run.resolvedHeartRateStatus, .no_samples)
        run.heartRateAverageBPM = 142; run.heartRateMaxBPM = 163
        XCTAssertEqual(run.resolvedHeartRateStatus, .recorded)
    }
}
