import XCTest
@testable import StrideCore

final class StrideCoreTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1000)
    private func timed(_ seconds: Double) -> TrainingBlock { TrainingBlock(title: "Run", durationSeconds: seconds) }

    func testDelayedTickAdvancesWithoutReplayingOldIntervals() {
        var clock = SessionTimeline(blocks: [timed(10), timed(10), timed(10)])
        clock.resume(at: start)
        let result = clock.update(at: start.addingTimeInterval(25), distance: 0)
        XCTAssertTrue(result.changed)
        XCTAssertEqual(clock.index, 2)
        XCTAssertEqual(clock.blockElapsed, 5)
        XCTAssertEqual(result.lateness, 5)
    }
    func testPauseTimeDoesNotCountTowardWorkout() {
        var clock = SessionTimeline(blocks: [timed(10), timed(10)])
        clock.resume(at: start)
        clock.pause(at: start.addingTimeInterval(7), distance: 0)
        _ = clock.update(at: start.addingTimeInterval(90), distance: 0)
        XCTAssertEqual(clock.elapsed, 7)
        clock.resume(at: start.addingTimeInterval(100))
        _ = clock.update(at: start.addingTimeInterval(103), distance: 0)
        XCTAssertEqual(clock.elapsed, 10)
        XCTAssertEqual(clock.index, 1)
    }
    func testDistanceTargetsAndCarryOver() {
        var clock = SessionTimeline(blocks: [TrainingBlock(title: "Run", distanceMeters: 1000), TrainingBlock(title: "Recover", distanceMeters: 500)])
        clock.resume(at: start)
        _ = clock.update(at: start.addingTimeInterval(10), distance: 1050)
        XCTAssertEqual(clock.index, 1)
        XCTAssertEqual(clock.blockStartDistance, 1000)
        _ = clock.update(at: start.addingTimeInterval(20), distance: 1500)
        XCTAssertTrue(clock.finished)
    }
    func testSkipResetsOnlyIntervalClock() {
        var clock = SessionTimeline(blocks: [timed(10), timed(10)])
        clock.resume(at: start)
        _ = clock.update(at: start.addingTimeInterval(3), distance: 50)
        clock.skip(distance: 50)
        XCTAssertEqual(clock.elapsed, 3)
        XCTAssertEqual(clock.blockElapsed, 0)
        XCTAssertEqual(clock.blockStartDistance, 50)
    }
    func testClockMovingBackwardDoesNotSubtractTime() {
        var clock = SessionTimeline(blocks: [timed(100)])
        clock.resume(at: start)
        _ = clock.update(at: start.addingTimeInterval(10), distance: 0)
        _ = clock.update(at: start.addingTimeInterval(5), distance: 0)
        _ = clock.update(at: start.addingTimeInterval(12), distance: 0)
        XCTAssertEqual(clock.elapsed, 12)
    }
    func testPlanRejectsAmbiguousTarget() {
        let block = TrainingBlock(title: "Invalid", durationSeconds: 30, distanceMeters: 100)
        let session = PlannedSession(title: "Run", scheduledDate: start, environment: .outdoor, blocks: [block])
        XCTAssertThrowsError(try PlanEnvelope(schemaVersion: 1, sessions: [session]).validated())
    }
    func testPackageRejectsMissingAudioReference() {
        let block = TrainingBlock(title: "Run", durationSeconds: 30, audioID: UUID())
        let session = PlannedSession(title: "Run", scheduledDate: start, environment: .treadmill, blocks: [block])
        let manifest = SessionPackageManifest(schemaVersion: 1, packageType: "stride.session", packageID: UUID(), session: session, audio: [])
        XCTAssertThrowsError(try manifest.validated())
    }
    private func fixture(_ name: String) throws -> Data {
        let directory = Bundle.module.resourceURL!.appendingPathComponent("Fixtures")
        return try Data(contentsOf: directory.appendingPathComponent(name))
    }
    func testReadsStoredAndDeflatedZIPs() throws {
        for name in ["stored.zip", "deflated.zip"] {
            let zip = try SafeZIP(data: fixture(name))
            let data = try zip.extract("session.json", limit: 256000)
            XCTAssertEqual(String(data: data, encoding: .utf8), "{\"hello\":\"stride\"}")
        }
    }
    func testRejectsTraversalSymlinksAndDuplicateNames() throws {
        for name in ["traversal.zip", "symlink.zip", "duplicate.zip"] {
            let data = try fixture(name)
            XCTAssertThrowsError(try SafeZIP(data: data), name)
        }
    }
    func testRejectsDamagedCRCAndOversizedExtraction() throws {
        let corrupt = try SafeZIP(data: fixture("bad-crc.zip"))
        XCTAssertThrowsError(try corrupt.extract("session.json", limit: 256000))
        let valid = try SafeZIP(data: fixture("deflated.zip"))
        XCTAssertThrowsError(try valid.extract("session.json", limit: 1))
        XCTAssertThrowsError(try SafeZIP(data: Data([0, 1, 2])))
    }
}
