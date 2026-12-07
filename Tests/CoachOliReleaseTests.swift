import XCTest
@testable import StrideCore

final class CoachOliReleaseTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!; c.firstWeekday = 2; c.minimumDaysInFirstWeek = 4; return c
    }
    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date { calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))! }
    func testSessionTargetsNeverReadDistanceFromTitle() {
        let blocks = [TrainingBlock(title: "Easy 4 km", durationSeconds: 300)]
        let total = SessionTargets(blocks: blocks)
        XCTAssertEqual(total.timedSeconds, 300); XCTAssertFalse(total.hasDistance)
        XCTAssertFalse(total.label.contains("km"))
    }
    func testMixedTargetsKeepUnitsSeparate() {
        let total = SessionTargets(blocks: [TrainingBlock(title: "Warm-up", durationSeconds: 60), TrainingBlock(title: "Run", distanceMeters: 500)])
        XCTAssertEqual(total.timedSeconds, 60); XCTAssertEqual(total.distanceMeters, 500)
        XCTAssertTrue(total.label.contains("timed")); XCTAssertTrue(total.label.contains("distance blocks"))
    }
    func testWeekIsMondayThroughSundayAcrossYearBoundary() {
        let week = TrainingCalendar.week(containing: date(2027,1,3), calendar: calendar)
        XCTAssertEqual(calendar.component(.weekday, from: week.start), 2)
        XCTAssertEqual(calendar.component(.day, from: week.start), 28)
        XCTAssertEqual(calendar.component(.month, from: week.start), 12)
        XCTAssertEqual(calendar.component(.day, from: week.end), 4)
    }
    func testWeekExcludesNextMondayAndUnfinishedDistance() {
        let now = date(2026,12,5)
        let session = PlannedSession(title: "Run", scheduledDate: now, environment: .outdoor, blocks: [TrainingBlock(title: "Run", durationSeconds: 10)])
        var record = RunRecord(id: UUID(), sessionID: session.id, title: session.title, startedAt: now, endedAt: now, environment: .outdoor, elapsedSeconds: 10, distanceMeters: 500, completedBlocks: 1, skippedBlocks: 0, plannedBlocks: 1, finished: true, effort: 5, notes: "", healthSaved: false)
        var next = record; next.id = UUID(); next.startedAt = date(2026,12,7)
        record.finished = false
        let week = DashboardWeek(now: now, sessions: [session], history: [record,next], reported: [], calendar: calendar)
        XCTAssertEqual(week.distanceMeters, 0); XCTAssertEqual(week.completedCount, 1) // same session completed early/elsewhere still matches by ID
    }
    func testPhasesDefaultToExistingActivityAndExplicitPhaseWins() {
        XCTAssertEqual(TrainingBlock(title: "Warm up", durationSeconds: 10).resolvedPhase, .warmup)
        XCTAssertEqual(TrainingBlock(title: "Recovery walk", durationSeconds: 10).resolvedPhase, .main)
        XCTAssertEqual(TrainingBlock(title: "Cool down", durationSeconds: 10).resolvedPhase, .cooldown)
        XCTAssertEqual(TrainingBlock(title: "Cue", durationSeconds: 10, activity: .run, phase: .warmup).resolvedPhase, .warmup)
    }
    func testOldPlanAndDataWithoutNewFieldsDecode() throws {
        let session = PlannedSession(title: "Old", scheduledDate: date(2026,12,5), environment: .outdoor, blocks: [TrainingBlock(title: "Run", durationSeconds: 10)])
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONCodec.encoder.encode(session)) as? [String: Any])
        object.removeValue(forKey: "briefingAudio"); object.removeValue(forKey: "briefingAudioID")
        let decoded = try JSONCodec.decoder.decode(PlannedSession.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertNil(decoded.briefingAudio); XCTAssertEqual(decoded.blocks[0].resolvedPhase, .main)
        var data = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONCodec.encoder.encode(AppData())) as? [String: Any])
        data.removeValue(forKey: "coachMessages"); data.removeValue(forKey: "seenMilestoneKeys")
        XCTAssertNil(try JSONCodec.decoder.decode(AppData.self, from: JSONSerialization.data(withJSONObject: data)).coachMessages)
    }
    func testBriefingPathMustBeListedAndSafe() throws {
        var session = PlannedSession(title: "Run", scheduledDate: date(2026,12,5), environment: .outdoor, blocks: [TrainingBlock(title: "Run", durationSeconds: 10)])
        session.briefingAudio = "briefing.mp3"
        let clip = PackageAudio(id: UUID(), name: "Briefing", path: "audio/briefing.mp3")
        let package = SessionPackageManifest(schemaVersion: 1, packageType: "stride.session", packageID: UUID(), session: session, audio: [clip])
        XCTAssertNoThrow(try package.validated())
        session.briefingAudio = "../escape.mp3"
        XCTAssertThrowsError(try PlanEnvelope(schemaVersion: 1, sessions: [session]).validated())
    }
    func testRecapsNeedRealRunIDAndAvailabilityIsExplicit() throws {
        var message = CoachMessage(id: UUID(), createdAt: date(2026,12,5), title: "Recap", text: "Coach supplied text", kind: .recap, moment: .climb)
        XCTAssertThrowsError(try message.validated())
        message.runID = UUID(); XCTAssertNoThrow(try message.validated())
        message.validFrom = date(2026,12,6); message.expiresAt = date(2026,12,7)
        XCTAssertFalse(message.isAvailable(at: date(2026,12,5)))
        XCTAssertTrue(message.isAvailable(at: date(2026,12,6)))
        XCTAssertFalse(message.isAvailable(at: date(2026,12,7)))
    }
    func testMessageAudioReferencesMustMatchManifest() {
        let message = CoachMessage(id: UUID(), createdAt: date(2026,12,5), title: "Note", text: "Rest well", kind: .restDay, moment: .recovery, audioID: UUID())
        let package = CoachMessageManifest(schemaVersion: 1, packageType: "stride.coach-message", packageID: UUID(), message: message, audio: [])
        XCTAssertThrowsError(try package.validated())
    }
    func testMilestoneDoesNotRepeatOrDeclareGoalComplete() {
        let goal = TrainingGoal(title: "5K", targetDate: date(2027,3,7), distanceKM: 5)
        let now = date(2027,3,1)
        let milestone = GoalMilestone.current(goal: goal, now: now, seen: [], calendar: calendar)
        XCTAssertNotNil(milestone)
        XCTAssertNil(GoalMilestone.current(goal: goal, now: now, seen: [milestone!.key], calendar: calendar))
        XCTAssertFalse(milestone!.text.contains("completed"))
    }
}
