import XCTest
@testable import StrideCore

final class CoachCopyTests: XCTestCase {
    func testElevationIsStrictlyOverFiftyAndNeverForWatch() {
        let gains: [Double?] = [nil, 13, 50, .nan, .infinity]
        for gain in gains {
            let options = CoachCopy.finishOptions(title: "Run 13", completed: true, distance: 4080, elevation: gain, elapsed: 2280)
            XCTAssertFalse(options.contains("You climbed."))
            XCTAssertTrue(options.allSatisfy { $0.contains("4.08") })
        }
        XCTAssertTrue(CoachCopy.finishOptions(title: "Run", completed: true, distance: 4080, elevation: 50.1, elapsed: 2280).contains("You climbed."))
        XCTAssertFalse(CoachCopy.finishOptions(title: "Run", completed: true, distance: 4080, elevation: 500, elapsed: 2280, watch: true).contains("You climbed."))
    }
    func testBookPrecedenceAndConservativeRecognition() {
        let options = CoachCopy.finishOptions(title: "Run 13 — Book Two", completed: true, distance: 4080, elevation: 80, elapsed: 2280)
        XCTAssertTrue(options.allSatisfy { $0.contains("Book Two") })
        XCTAssertNil(CoachCopy.bookLabel(in: "Run — Your next chapter"))
        XCTAssertNil(CoachCopy.bookLabel(in: "Notebook Two"))
    }
    func testPartialRunNeverGetsCompletedOrElevationCopy() {
        let options = CoachCopy.finishOptions(title: "Book Two", completed: false, distance: 2830, elevation: 80, elapsed: 200)
        XCTAssertTrue(options.allSatisfy { $0.contains("2.83") })
        XCTAssertFalse(options.contains("You climbed."))
        XCTAssertFalse(options.joined().contains("banked"))
    }
    func testMissingDistanceDoesNotBecomePlannedDistanceOrPraise() {
        for distance in [0, -1, Double.nan, .infinity] {
            XCTAssertEqual(CoachCopy.finishOptions(title: "6 km planned", completed: true, distance: distance, elevation: 80, elapsed: 120), ["2:00 recorded."])
        }
    }
    func testShuffleConsumesEachVariantAndPersistsAcrossRestore() throws {
        var bag = CopyShuffleBag()
        var previous: Int?
        for _ in 0..<30 {
            var cycle: [Int] = []
            for _ in 0..<5 {
                let next = bag.next(count: 5)
                XCTAssertNotEqual(next, previous)
                cycle.append(next); previous = next
                bag = try JSONDecoder().decode(CopyShuffleBag.self, from: JSONEncoder().encode(bag))
            }
            XCTAssertEqual(Set(cycle), Set(0..<5))
        }
    }
    func testIdleUsesScheduledDateAndFirstCueUsesActualSession() {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 12))!
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now)!
        let session = PlannedSession(title: "Run 13 — Easy", scheduledDate: tomorrow, environment: .outdoor, blocks: [TrainingBlock(title: "Warm-up 1", durationSeconds: 60, instruction: "Walk gently.")], plannedStartTime: "08:20")
        XCTAssertEqual(CoachCopy.idle(nil, now: now, calendar: calendar), "Rest day.")
        XCTAssertEqual(CoachCopy.idle(session, now: now, calendar: calendar), "Run 13 · tomorrow 08:20")
        XCTAssertTrue(CoachCopy.initialCue(session).contains("Warm-up 1"))
        XCTAssertTrue(CoachCopy.initialCue(session).contains("Walk gently."))
        XCTAssertFalse(CoachCopy.todayFallback(session).contains("Ready when"))
    }
}
