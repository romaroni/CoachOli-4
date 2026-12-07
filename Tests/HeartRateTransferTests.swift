import XCTest
@testable import StrideCore

final class HeartRateTransferTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private func sample(_ seconds: Double, _ bpm: Double) -> RunHeartRateSample {
        RunHeartRateSample(id: UUID(), date: start.addingTimeInterval(seconds), bpm: bpm)
    }
    private func run() -> RunRecord {
        var record = RunRecord(id: UUID(), sessionID: UUID(), title: "Run", startedAt: start, endedAt: start.addingTimeInterval(100), environment: .outdoor,
                               elapsedSeconds: 80, distanceMeters: 1000, completedBlocks: 1, skippedBlocks: 0, plannedBlocks: 1,
                               finished: true, effort: 5, notes: "", healthSaved: false)
        record.heartRateActiveWindows = [RunActiveWindow(start: start, end: start.addingTimeInterval(40)), RunActiveWindow(start: start.addingTimeInterval(60), end: start.addingTimeInterval(100))]
        return record
    }
    func testPauseAndOutsideRunExcludedWithoutInterpolation() {
        let record = run()
        let samples = [sample(-1, 200), sample(0, 120), sample(20, 140), sample(40, 220), sample(50, 230), sample(60, 160), sample(99, 180), sample(100, 240)]
        let accepted = HeartRateSeries.merge([], samples, windows: record.heartRateActiveWindows!)
        XCTAssertEqual(accepted.map(\.bpm), [120,140,160,180])
        let metrics = HeartRateSeries.metrics(accepted)
        XCTAssertEqual(metrics.average, 150); XCTAssertEqual(metrics.maximum, 180)
    }
    func testPartialCoverageStillProducesRealNumbers() {
        let record = run()
        let accepted = HeartRateSeries.merge([], [sample(20, 142)], windows: record.heartRateActiveWindows!)
        XCTAssertEqual(HeartRateSeries.metrics(accepted).average, 142)
        XCTAssertEqual(HeartRateSeries.metrics(accepted).maximum, 142)
        XCTAssertEqual(accepted.count, 1)
    }
    func testDuplicateRetryOutOfOrderAndSameTimestampDoNotDoubleCount() {
        let record = run(), first = sample(10, 120), second = sample(30, 150)
        var alias = first; alias.id = UUID()
        let accepted = HeartRateSeries.merge([second], [first, second, alias], windows: record.heartRateActiveWindows!)
        XCTAssertEqual(accepted.map(\.bpm), [120,150])
        XCTAssertEqual(HeartRateSeries.metrics(accepted).average, 135)
    }
    func testWrongRunOrSessionNeverChangesRecord() {
        var record = run()
        record.applyHeartRate(HeartRateBatch(runID: UUID(), sessionID: record.sessionID, samples: [sample(10, 150)]))
        record.applyHeartRate(HeartRateBatch(runID: record.id, sessionID: UUID(), samples: [sample(10, 150)]))
        XCTAssertNil(record.heartRateSamples); XCTAssertNil(record.heartRateAverageBPM)
    }
    func testLateDeliveryUpdatesOnlyMatchingSavedRunAndExplainsHealthDifference() {
        var record = run(); record.healthSaved = true; record.healthHeartRateSampleCount = 1
        let first = sample(10, 120), late = sample(30, 160)
        record.applyHeartRate(HeartRateBatch(runID: record.id, sessionID: record.sessionID, samples: [first], final: true))
        // Final capture marker can arrive before an earlier queued batch. It must not close ingestion.
        record.applyHeartRate(HeartRateBatch(runID: record.id, sessionID: record.sessionID, samples: [late]))
        XCTAssertEqual(record.heartRateAverageBPM, 140); XCTAssertEqual(record.heartRateMaxBPM, 160)
        XCTAssertEqual(record.heartRateCaptureEnded, true)
        XCTAssertTrue(record.heartRateHealthNote?.contains("Later deliveries") == true)
    }
    func testPhoneOnlyKeepsNullsAndNoSamplesReason() throws {
        var record = run()
        record.applyHeartRate(HeartRateBatch(runID: record.id, sessionID: record.sessionID, samples: [], final: true))
        XCTAssertNil(record.heartRateAverageBPM); XCTAssertNil(record.heartRateMaxBPM)
        XCTAssertEqual(record.resolvedHeartRateStatus, .no_samples)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONCodec.encoder.encode(CoachingRunExport(record: record))) as? [String: Any])
        XCTAssertTrue(object["heartRateAverageBPM"] is NSNull)
        XCTAssertTrue(object["heartRateMaxBPM"] is NSNull)
        XCTAssertEqual(object["heartRateStatus"] as? String, "no_samples")
    }
    func testExportOmitsRawSeriesButGivesMeasurementCount() throws {
        var record = run()
        record.applyHeartRate(HeartRateBatch(runID: record.id, sessionID: record.sessionID, samples: [sample(10, 141),sample(20, 161)]))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONCodec.encoder.encode(CoachingRunExport(record: record))) as? [String: Any])
        XCTAssertNil(object["heartRateSamples"]); XCTAssertNil(object["heartRateActiveWindows"])
        XCTAssertEqual(object["heartRateSampleCount"] as? Int, 2)
        XCTAssertEqual(object["heartRateAverageBPM"] as? Double, 151)
        let restored = try JSONCodec.decoder.decode(RunRecord.self, from: JSONCodec.encoder.encode(record))
        XCTAssertEqual(restored.heartRateSamples, record.heartRateSamples)
    }
    func testSubsecondPauseBoundariesSurviveLegacyJSONCodec() throws {
        let window = RunActiveWindow(start: start.addingTimeInterval(0.25), end: start.addingTimeInterval(40.5))
        let restored = try JSONCodec.decoder.decode(RunActiveWindow.self, from: JSONCodec.encoder.encode(window))
        XCTAssertEqual(restored, window)
        XCTAssertFalse(restored.contains(start.addingTimeInterval(40.5)))
        XCTAssertTrue(restored.contains(start.addingTimeInterval(40.499)))
        let measurement = sample(39.75, 142)
        let decoded = try JSONCodec.decoder.decode(RunHeartRateSample.self, from: JSONCodec.encoder.encode(measurement))
        XCTAssertEqual(decoded, measurement)
    }
    func testMalformedAndOversizedBatchRejected() {
        let record = run()
        XCTAssertFalse(HeartRateBatch(runID: record.id, sessionID: record.sessionID, samples: [sample(10, .nan)]).valid)
        XCTAssertFalse(HeartRateBatch(runID: record.id, sessionID: record.sessionID, samples: [sample(10, 0)]).valid)
        XCTAssertFalse(HeartRateBatch(runID: record.id, sessionID: record.sessionID, samples: (0..<101).map { sample(Double($0), 150) }).valid)
    }
}
