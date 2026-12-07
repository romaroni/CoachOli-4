import XCTest
@testable import StrideCore

final class RunPresentationTests: XCTestCase {
    func testCueFragmentsAggregateIntoActivityBouts() {
        let blocks = [BlockActivity.warmup, .warmup, .run, .run, .walk, .run, .run, .cooldown, .cooldown].map {
            TrainingBlock(title: "Cue", durationSeconds: 10, activity: $0)
        }
        let stations = RunPresentation.stations(for: blocks)
        XCTAssertEqual(stations.first { $0.activity == .warmup }?.count, 1)
        XCTAssertEqual(stations.first { $0.activity == .run }?.count, 2)
        XCTAssertEqual(stations.first { $0.activity == .walk }?.count, 1)
        XCTAssertEqual(stations.first { $0.activity == .cooldown }?.count, 1)
        XCTAssertEqual(stations.count, 4)
    }
    func testRecordedRunLeavesPlanEvenIfEndedEarlyWithoutMutatingHistory() {
        let date = Date(timeIntervalSince1970: 1000)
        let first = PlannedSession(title: "First", scheduledDate: date, environment: .outdoor, blocks: [TrainingBlock(title: "Run", durationSeconds: 10)])
        let second = PlannedSession(title: "Second", scheduledDate: date, environment: .outdoor, blocks: first.blocks)
        let record = RunRecord(id: UUID(), sessionID: first.id, title: first.title, startedAt: date, endedAt: date, environment: .outdoor, elapsedSeconds: 5, distanceMeters: 10, completedBlocks: 0, skippedBlocks: 0, plannedBlocks: 1, finished: false, effort: 5, notes: "", healthSaved: false)
        let scheduled = RunPresentation.scheduled(sessions: [first, second], history: [record])
        XCTAssertEqual(scheduled.map(\.id), [second.id])
        XCTAssertFalse(record.finished)
    }
}
