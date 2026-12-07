import XCTest
@testable import StrideCore

final class HealthHistoryTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private func health(_ meters: Double? = 4000, activity: HealthActivity = .running) -> HealthWorkoutRecord {
        HealthWorkoutRecord(id: UUID(), startedAt: start, endedAt: start.addingTimeInterval(1800), durationSeconds: 1800, distanceMeters: meters,
                            activity: activity, sourceName: "Coach Oli", sourceBundleIdentifier: "personal.running.Stride", recoveredCoachOli: true)
    }
    private func native() -> RunRecord {
        RunRecord(id: UUID(), sessionID: UUID(), title: "Run", startedAt: start, endedAt: start.addingTimeInterval(1800), environment: .outdoor,
                  elapsedSeconds: 1800, distanceMeters: 4000, completedBlocks: 1, skippedBlocks: 0, plannedBlocks: 1, finished: true, effort: 5, notes: "", healthSaved: true)
    }
    func testUnknownsStayNullAndNoCoachedFieldsAreInvented() throws {
        let record = health(nil)
        let encoded = try JSONCodec.encoder.encode(record)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        XCTAssertTrue(object["distanceMeters"] is NSNull)
        XCTAssertTrue(object["heartRateAverageBPM"] is NSNull)
        XCTAssertTrue(object["heartRateMaxBPM"] is NSNull)
        for key in ["effort", "sessionID", "blocks", "finished", "notes"] { XCTAssertNil(object[key]) }
        let restored = try JSONCodec.decoder.decode(HealthWorkoutRecord.self, from: encoded)
        XCTAssertNil(restored.distanceMeters); XCTAssertEqual(restored.id, record.id)
    }
    func testExactDuplicatesSkippedAcrossImportAndNativeHealthIDs() {
        let first = health(), second = health()
        var native = self.native(); native.healthWorkoutID = second.id
        XCTAssertTrue(HealthHistoryRules.newRecords([first, first, second], health: [first], native: [native]).isEmpty)
        XCTAssertEqual(HealthHistoryRules.newRecords([first, first], health: [], native: []).count, 1)
    }
    func testPossibleOverlapIsFlaggedButDoesNotInventIdentity() {
        let candidate = health()
        XCTAssertTrue(HealthHistoryRules.possibleOverlap(candidate, native: [native()], reported: []))
        XCTAssertFalse(HealthHistoryRules.alreadyImported(candidate, health: [], native: [native()]))
        XCTAssertEqual(HealthHistoryRules.newRecords([candidate], health: [], native: [native()]).count, 1) // explicit user choice can keep a genuinely separate workout
    }
    func testSourceClassificationAcceptsOldNameOrSameBundleWithoutGuessingSubstrings() {
        XCTAssertTrue(HealthHistoryRules.isCoachOli(name: "Stride", bundle: "old.bundle", currentBundle: "new.bundle"))
        XCTAssertTrue(HealthHistoryRules.isCoachOli(name: "Unknown old title", bundle: "personal.running.Stride", currentBundle: "personal.running.Stride"))
        XCTAssertFalse(HealthHistoryRules.isCoachOli(name: "My Stride Training", bundle: "other.app", currentBundle: "new.bundle"))
    }
    func testUnknownDistanceAndWalkingDoNotInflateRunningTotals() {
        let run = health(), unknown = health(nil), walk = health(7000, activity: .walking)
        let totals = HealthHistoryRules.eligibleTotals([run,run,unknown,walk], native: [])
        XCTAssertEqual(totals.count, 2); XCTAssertEqual(totals.meters, 4000)
        XCTAssertEqual(totals.seconds, 3600); XCTAssertEqual(totals.unknownDistances, 1)
        XCTAssertEqual(HealthHistoryRules.eligibleTotals([walk], native: [], activity: .walking).meters, 7000)
    }
    func testInsightsDeduplicateNativeHealthIDAndSeparateActivities() {
        let record = health(), walk = health(3000, activity: .walking)
        var native = self.native(); native.healthWorkoutID = record.id
        let running = HealthHistoryInsights.observations(health: [record,record,walk], native: [native], activity: .running)
        XCTAssertEqual(running.count, 1); XCTAssertEqual(running[0].distance, 4000)
        XCTAssertEqual(HealthHistoryInsights.observations(health: [record,walk], native: [native], activity: .walking).count, 1)
    }
    func testHistoryAndCoachExportKeepHealthDataSeparate() throws {
        let record = health(nil)
        let export = CoachingHistoryExport(goal: nil, runs: [], healthWorkouts: [record])
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONCodec.encoder.encode(export)) as? [String: Any])
        XCTAssertTrue((object["runs"] as? [[String: Any]])?.isEmpty == true)
        XCTAssertEqual((object["healthWorkouts"] as? [[String: Any]])?.count, 1)
        let request = CoachReviewRequest(generatedAt: start, timezone: "UTC", goal: nil, sessions: [], runs: [], questions: [], healthWorkouts: [record])
        let coach = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONCodec.encoder.encode(request)) as? [String: Any])
        XCTAssertNotNil(coach["healthHistoryNotes"])
        XCTAssertEqual((coach["healthWorkouts"] as? [[String: Any]])?.count, 1)
    }
    func testOldAppDataStillDecodesWithNoHealthHistory() throws {
        let encoded = try JSONCodec.encoder.encode(AppData())
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "healthWorkouts")
        let restored = try JSONCodec.decoder.decode(AppData.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertNil(restored.healthWorkouts)
    }
    func testInvalidMeasurementsCannotEnterImportOrTotals() {
        var invalid = health(); invalid.distanceMeters = -.infinity
        var reversed = health(); reversed.endedAt = start.addingTimeInterval(-1)
        XCTAssertTrue(HealthHistoryRules.newRecords([invalid,reversed], health: [], native: []).isEmpty)
        XCTAssertEqual(HealthHistoryRules.eligibleTotals([invalid,reversed], native: []).count, 0)
    }
}
