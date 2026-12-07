import XCTest
@testable import StrideCore

final class SessionProgressTests: XCTestCase {
    func testTimedIntervalContributesOnlyItsShare() {
        XCTAssertEqual(SessionProgress.fraction(blockCount: 4, blockIndex: 1, elapsed: 15, duration: 30, distance: 0, targetDistance: nil), 0.375)
    }
    func testDistanceIntervalContributesPartialProgress() {
        XCTAssertEqual(SessionProgress.fraction(blockCount: 4, blockIndex: 2, elapsed: 10, duration: nil, distance: 250, targetDistance: 500), 0.625)
    }
    func testMixedTargetsAreWeightedByIntervalNotIncompatibleUnits() {
        let blocks = [TrainingBlock(title: "Run", durationSeconds: 10), TrainingBlock(title: "Walk", distanceMeters: 100)]
        var timeline = SessionTimeline(blocks: blocks)
        let start = Date(timeIntervalSince1970: 1000)
        timeline.resume(at: start)
        _ = timeline.update(at: start.addingTimeInterval(10), distance: 0)
        _ = timeline.update(at: start.addingTimeInterval(15), distance: 50)
        XCTAssertEqual(SessionProgress.fraction(blockCount: 2, blockIndex: timeline.index, elapsed: timeline.blockElapsed, duration: nil, distance: 50, targetDistance: 100), 0.75)
    }
    func testClampFinishedEmptyInvalidAndNonfiniteInputs() {
        XCTAssertEqual(SessionProgress.fraction(blockCount: 0, blockIndex: 0, elapsed: 0, duration: nil, distance: 0, targetDistance: nil), 0)
        XCTAssertEqual(SessionProgress.fraction(blockCount: 4, blockIndex: 4, elapsed: 0, duration: nil, distance: 0, targetDistance: nil), 1)
        XCTAssertEqual(SessionProgress.fraction(blockCount: 4, blockIndex: 0, elapsed: 1000, duration: 10, distance: 0, targetDistance: nil), 0.25)
        XCTAssertEqual(SessionProgress.fraction(blockCount: 4, blockIndex: -2, elapsed: .nan, duration: 10, distance: 0, targetDistance: nil), 0)
    }
    func testPauseLeavesProgressUnchangedAndSkipAdvancesIt() {
        var timeline = SessionTimeline(blocks: [TrainingBlock(title: "Run", durationSeconds: 10), TrainingBlock(title: "Walk", durationSeconds: 10)])
        let start = Date(timeIntervalSince1970: 1000)
        timeline.resume(at: start)
        timeline.pause(at: start.addingTimeInterval(5), distance: 0)
        _ = timeline.update(at: start.addingTimeInterval(100), distance: 0)
        XCTAssertEqual(SessionProgress.fraction(blockCount: 2, blockIndex: timeline.index, elapsed: timeline.blockElapsed, duration: 10, distance: 0, targetDistance: nil), 0.25)
        timeline.skip(distance: 0)
        XCTAssertEqual(SessionProgress.fraction(blockCount: 2, blockIndex: timeline.index, elapsed: timeline.blockElapsed, duration: 10, distance: 0, targetDistance: nil), 0.5)
    }
}
