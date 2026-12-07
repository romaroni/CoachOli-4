import XCTest
@testable import StrideCore

final class RouteAndCoachReviewTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1000)
    private func point(_ seconds: Double, longitude: Double = 0, accuracy: Double = 5) -> GPSRoutePoint {
        GPSRoutePoint(latitude: 0, longitude: longitude, timestamp: start.addingTimeInterval(seconds), horizontalAccuracy: accuracy)
    }
    func testNormalGPSAddsRouteAndDistance() {
        var route = GPSRouteRecorder()
        XCTAssertEqual(route.append(point(0), now: start), 0)
        let delta = route.append(point(10, longitude: 0.0005), now: start.addingTimeInterval(10))
        XCTAssertEqual(delta ?? -1, 55.6, accuracy: 0.2)
        XCTAssertEqual(route.segments.count, 1)
        XCTAssertEqual(route.segments[0].points.count, 2)
    }
    func testPauseDoesNotDrawOrCountConnectingLine() {
        var route = GPSRouteRecorder()
        _ = route.append(point(0), now: start)
        route.breakSegment()
        XCTAssertEqual(route.append(point(10, longitude: 0.1), now: start.addingTimeInterval(10)), 0)
        XCTAssertEqual(route.segments.count, 2)
    }
    func testGPSGapStartsNewSegment() {
        var route = GPSRouteRecorder()
        _ = route.append(point(0), now: start)
        XCTAssertEqual(route.append(point(30, longitude: 0.1), now: start.addingTimeInterval(30)), 0)
        XCTAssertEqual(route.segments.count, 2)
    }
    func testRejectsTeleportStaleAndBadAccuracyWithoutChangingAnchor() {
        var route = GPSRouteRecorder()
        _ = route.append(point(0), now: start)
        XCTAssertNil(route.append(point(2, longitude: 1), now: start.addingTimeInterval(2)))
        XCTAssertNil(route.append(point(4, longitude: 0.0001, accuracy: 100), now: start.addingTimeInterval(4)))
        XCTAssertNil(route.append(point(2), now: start.addingTimeInterval(20)))
        XCTAssertEqual(route.append(point(10, longitude: 0.0005), now: start.addingTimeInterval(10)) ?? -1, 55.6, accuracy: 0.2)
    }
    func testRejectsOutOfOrderAndInvalidCoordinates() {
        var route = GPSRouteRecorder()
        _ = route.append(point(4), now: start.addingTimeInterval(4))
        XCTAssertNil(route.append(point(3), now: start.addingTimeInterval(4)))
        var bad = point(6); bad.latitude = 91
        XCTAssertNil(route.append(bad, now: start.addingTimeInterval(6)))
        XCTAssertEqual(route.segments[0].points.count, 1)
    }
    func testPointLimitIsExplicit() {
        var route = GPSRouteRecorder(maxPoints: 2)
        for second in [0.0, 5, 10] {
            _ = route.append(point(second, longitude: second * 0.00001), now: start.addingTimeInterval(second))
        }
        XCTAssertEqual(route.segments.flatMap(\.points).count, 2)
        XCTAssertTrue(route.truncated)
    }
    func testGPXEscapesTitleAndPreservesSegments() {
        let segments = [GPSRouteSegment(id: UUID(), points: [point(0)]), GPSRouteSegment(id: UUID(), points: [point(10)])]
        let xml = GPXRouteExport.document(title: "Run & <park>", segments: segments)
        XCTAssertTrue(xml.contains("Run &amp; &lt;park&gt;"))
        XCTAssertEqual(xml.components(separatedBy: "<trkseg>").count - 1, 2)
    }
    private func oldRecordJSON() -> Data {
        Data("""
        {"id":"00000000-0000-0000-0000-000000000001","sessionID":"00000000-0000-0000-0000-000000000002","title":"Old run","startedAt":"2026-01-01T12:00:00Z","endedAt":"2026-01-01T12:10:00Z","environment":"outdoor","elapsedSeconds":600,"distanceMeters":1000,"completedBlocks":1,"skippedBlocks":0,"plannedBlocks":1,"finished":true,"effort":5,"notes":"Felt good","healthSaved":false}
        """.utf8)
    }
    func testOldSavedHistoryAndDatabaseStillDecode() throws {
        let record = try JSONCodec.decoder.decode(RunRecord.self, from: oldRecordJSON())
        XCTAssertNil(record.routeSegments); XCTAssertEqual(record.distanceMeters, 1000)
        let data = try JSONCodec.decoder.decode(AppData.self, from: Data("{\"sessions\":[],\"audio\":[],\"history\":[]}".utf8))
        XCTAssertNil(data.coachReview)
    }
    func testCoachingSummaryDropsRouteButPreservesPerformance() throws {
        var record = try JSONCodec.decoder.decode(RunRecord.self, from: oldRecordJSON())
        record.routeSegments = [GPSRouteSegment(id: UUID(), points: [point(0)])]
        record.routeTruncated = false
        let data = try JSONCodec.encoder.encode(record.withoutRoute)
        let object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        XCTAssertNil(object["routeSegments"]); XCTAssertNil(object["routeTruncated"])
        XCTAssertEqual(object["distanceMeters"] as? Int, 1000)
        XCTAssertEqual(object["notes"] as? String, "Felt good")
    }
    private func review() -> CoachReview {
        CoachReview(schemaVersion: 1, packageType: "stride.coach-review", id: UUID(), createdAt: start,
            coachName: "Olivia", goal: nil, objectives: ["Confirm the goal"],
            performanceSummary: "No runs supplied; unable to assess performance.", sessions: [], appFeedback: [])
    }
    func testReviewRejectsWrongFormatAndDuplicateRunAssessments() {
        var value = review(); value.packageType = "wrong"
        XCTAssertThrowsError(try value.validated())
        value = review(); let id = UUID()
        value.sessions = [CoachSessionAssessment(runID: id, assessment: "First"), CoachSessionAssessment(runID: id, assessment: "Duplicate")]
        XCTAssertThrowsError(try value.validated())
    }
    func testReviewCanHonestlyHaveNoGoalOrPriorRuns() throws {
        let value = try review().validated()
        XCTAssertNil(value.goal); XCTAssertTrue(value.sessions.isEmpty)
    }
}
