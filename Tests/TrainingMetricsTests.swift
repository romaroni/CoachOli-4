import XCTest
@testable import StrideCore

final class TrainingMetricsTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1000)

    func testDelayedBoundarySplitsTimeAndDistanceConservatively() {
        var clock = SessionTimeline(blocks: [TrainingBlock(title: "Run", durationSeconds: 10), TrainingBlock(title: "Walk", durationSeconds: 10)])
        clock.markDistanceSource("gps_interpolated")
        clock.resume(at: start)
        _ = clock.update(at: start.addingTimeInterval(15), distance: 150)
        let results = clock.blockResults
        XCTAssertEqual(results[0].elapsedSeconds, 10)
        XCTAssertEqual(results[0].distanceMeters!, 100, accuracy: 0.001)
        XCTAssertEqual(results[1].elapsedSeconds, 5)
        XCTAssertEqual(results[1].distanceMeters!, 50, accuracy: 0.001)
        XCTAssertTrue(results[0].completed)
        XCTAssertFalse(results[1].completed)
    }
    func testDistanceBoundarySplitsElapsedAndPreservesOvershoot() {
        var clock = SessionTimeline(blocks: [TrainingBlock(title: "Run", distanceMeters: 100), TrainingBlock(title: "Walk", distanceMeters: 100)])
        clock.markDistanceSource("gps_interpolated"); clock.resume(at: start)
        _ = clock.update(at: start.addingTimeInterval(15), distance: 150)
        XCTAssertEqual(clock.blockResults[0].elapsedSeconds, 10, accuracy: 0.001)
        XCTAssertEqual(clock.blockResults[1].elapsedSeconds, 5, accuracy: 0.001)
        XCTAssertEqual(clock.blockStartDistance, 100)
    }
    func testPauseSkipAndUnavailableDistance() {
        var clock = SessionTimeline(blocks: [TrainingBlock(title: "Run", durationSeconds: 10), TrainingBlock(title: "Walk", durationSeconds: 10)])
        clock.resume(at: start)
        clock.pause(at: start.addingTimeInterval(3), distance: 0)
        clock.resume(at: start.addingTimeInterval(100))
        _ = clock.update(at: start.addingTimeInterval(102), distance: 0)
        clock.skip(distance: 0)
        XCTAssertEqual(clock.blockResults[0].elapsedSeconds, 5)
        XCTAssertTrue(clock.blockResults[0].skipped)
        XCTAssertNil(clock.blockResults[0].distanceMeters)
    }
    func testFinalTickDoesNotInflateTimePastPlan() {
        var clock = SessionTimeline(blocks: [TrainingBlock(title: "Run", durationSeconds: 10)])
        clock.resume(at: start)
        _ = clock.update(at: start.addingTimeInterval(25), distance: 0)
        XCTAssertEqual(clock.elapsed, 10)
        XCTAssertEqual(clock.blockResults[0].elapsedSeconds, 10)
    }
    func testActivityClassificationDoesNotCountRecoveryAsRunning() {
        XCTAssertEqual(TrainingBlock(title: "Run recovery walk", durationSeconds: 10).resolvedActivity, .walk)
        XCTAssertEqual(TrainingBlock(title: "Cool-down", durationSeconds: 10).resolvedActivity, .cooldown)
        XCTAssertEqual(TrainingBlock(title: "Cue 4", durationSeconds: 10).resolvedActivity, .other)
        XCTAssertEqual(TrainingBlock(title: "Cue 4", durationSeconds: 10, activity: .run).resolvedActivity, .run)
    }
    func testPlannedStartTimeValidationAndNoonDatePreserved() throws {
        XCTAssertTrue(PlannedSession.isValidStartTime("08:20"))
        for value in ["24:00", "08:60", "8:20", "08:20:00", "noon"] { XCTAssertFalse(PlannedSession.isValidStartTime(value)) }
        let session = PlannedSession(title: "Run", scheduledDate: start, environment: .outdoor, blocks: [TrainingBlock(title: "Run", durationSeconds: 10)], plannedStartTime: "08:20")
        let decoded = try JSONCodec.decoder.decode(PlannedSession.self, from: JSONCodec.encoder.encode(session))
        XCTAssertEqual(decoded.scheduledDate, start)
        XCTAssertEqual(decoded.plannedStartTime, "08:20")
    }
    func testRequestEmitsNullGoalAndBothSchemas() throws {
        let request = CoachReviewRequest(generatedAt: start, timezone: "America/New_York", goal: nil, sessions: [], runs: [], questions: [])
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONCodec.encoder.encode(request)) as? [String: Any])
        XCTAssertTrue(object["goal"] is NSNull)
        XCTAssertNotNil(object["planSchemaJSON"] as? String)
        XCTAssertNotNil(object["responseSchemaJSON"] as? String)
    }
    func testLegacyRunMetricsExportAsNullWithoutCoordinates() throws {
        let record = RunRecord(id: UUID(), sessionID: UUID(), title: "Legacy", startedAt: start, endedAt: start, environment: .outdoor, elapsedSeconds: 1, distanceMeters: 0, completedBlocks: 0, skippedBlocks: 0, plannedBlocks: 1, finished: false, effort: 5, notes: "", healthSaved: false)
        let oldJSON = try JSONCodec.encoder.encode(record)
        let decoded = try JSONCodec.decoder.decode(RunRecord.self, from: oldJSON)
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONCodec.encoder.encode(CoachingRunExport(record: decoded))) as? [String: Any])
        for key in ["blocks", "runBlockDistanceMeters", "runBlockElapsedSeconds", "heartRateAverageBPM", "heartRateMaxBPM", "elevationGainMeters", "audioClipsCutOff"] { XCTAssertTrue(obj[key] is NSNull, key) }
        XCTAssertNil(obj["routeSegments"])
    }

    func testRunningTotalsExcludeWalkAndKeepUnknownDistanceNull() {
        let run = BlockResult(id: UUID(), title: "Run", activity: .run, completed: true, skipped: false, elapsedSeconds: 10, distanceMeters: 100, distanceSource: "gps_interpolated")
        var walk = run; walk.id = UUID(); walk.activity = .walk; walk.elapsedSeconds = 20
        var unknown = run; unknown.id = UUID(); unknown.distanceMeters = nil
        XCTAssertEqual(RunningTotals(blocks: [run, walk]).elapsedSeconds, 10)
        XCTAssertEqual(RunningTotals(blocks: [run, walk]).distanceMeters, 100)
        XCTAssertNil(RunningTotals(blocks: [run, unknown]).distanceMeters)
        XCTAssertNil(RunningTotals(blocks: nil).elapsedSeconds)
    }
    func testLegacySessionDecodesAndConfirmationDoesNotInventAnInterval() throws {
        let session = PlannedSession(title: "Legacy", scheduledDate: start, environment: .outdoor, blocks: [TrainingBlock(title: "Run", durationSeconds: 10)])
        var obj = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONCodec.encoder.encode(session)) as? [String: Any])
        obj.removeValue(forKey: "plannedStartTime")
        let decoded = try JSONCodec.decoder.decode(PlannedSession.self, from: JSONSerialization.data(withJSONObject: obj))
        XCTAssertNil(decoded.plannedStartTime)
        XCTAssertNil(decoded.blocks[0].activity)
        var record = RunRecord(id: UUID(), sessionID: session.id, title: "Run", startedAt: start, endedAt: start, environment: .outdoor, elapsedSeconds: 10, distanceMeters: 100, completedBlocks: 8, skippedBlocks: 0, plannedBlocks: 9, finished: false, effort: 5, notes: "", healthSaved: false)
        record.confirmCooldownCompletion()
        XCTAssertTrue(record.finished)
        XCTAssertEqual(record.completedBlocks, 8)
        XCTAssertEqual(record.elapsedSeconds, 10)
    }
}
