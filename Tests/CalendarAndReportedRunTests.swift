import XCTest
@testable import StrideCore

final class CalendarAndReportedRunTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!; c.firstWeekday = 2
        return c
    }
    func testMonthCellsContainActualDayValuesAndUniqueStableIDs() throws {
        for year in [2026, 2028] {
            for month in 1...12 {
                let date = try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: 15)))
                let cells = CalendarMonth.cells(containing: date, calendar: calendar)
                let dates = cells.compactMap(\.date)
                XCTAssertEqual(dates.count, calendar.range(of: .day, in: .month, for: date)!.count)
                XCTAssertEqual(Set(cells.map(\.id)).count, cells.count)
                XCTAssertEqual(dates.map { calendar.component(.day, from: $0) }, Array(1...dates.count))
                XCTAssertEqual(cells.map(\.id), CalendarMonth.cells(containing: date, calendar: calendar).map(\.id))
            }
        }
    }
    func testMonthTransitionDoesNotReuseCellIdentityOrArrayIndex() throws {
        let january = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 1, day: 31)))
        let february = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 2, day: 1)))
        let first = CalendarMonth.cells(containing: january, calendar: calendar)
        let second = CalendarMonth.cells(containing: february, calendar: calendar)
        XCTAssertTrue(Set(first.map(\.id)).isDisjoint(with: Set(second.map(\.id))))
        XCTAssertEqual(first.compactMap(\.date).count, 31)
        XCTAssertEqual(second.compactMap(\.date).count, 28)
        XCTAssertEqual(CalendarMonth.weekdays(calendar: calendar).count, 7)
    }
    func testManualRunPreservesUnknownsAndIsExplicitlyLabeled() throws {
        let record = ReportedRun(sessionID: nil, title: "Run 2", date: Date(timeIntervalSince1970: 1000), status: .completed, elapsedSeconds: nil, distanceMeters: nil, effort: nil, notes: "Reported after the run")
        _ = try record.validated()
        let data = try JSONCodec.encoder.encode(record)
        let decoded = try JSONCodec.decoder.decode(ReportedRun.self, from: data)
        XCTAssertNil(decoded.elapsedSeconds); XCTAssertNil(decoded.distanceMeters)
        XCTAssertEqual(decoded.source, "manually_reported")
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertTrue(object["distanceMeters"] is NSNull)
        XCTAssertEqual(object["source"] as? String, "manually_reported")
    }
    func testLegacyAppDataDecodesWithoutManualHistory() throws {
        let data = try JSONCodec.encoder.encode(AppData())
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "reportedHistory")
        let decoded = try JSONCodec.decoder.decode(AppData.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertNil(decoded.reportedHistory)
    }
    func testReportedSessionLeavesScheduledListAndInvalidMeasurementsFail() throws {
        let session = PlannedSession(title: "Run 1", scheduledDate: Date(), environment: .outdoor, blocks: [TrainingBlock(title: "Run", durationSeconds: 10)])
        var record = ReportedRun(sessionID: session.id, title: session.title, date: session.scheduledDate, status: .endedEarly, elapsedSeconds: nil, distanceMeters: nil, effort: nil, notes: "")
        XCTAssertTrue(RunPresentation.scheduled(sessions: [session], history: [], reported: [record]).isEmpty)
        record.distanceMeters = -10
        XCTAssertThrowsError(try record.validated())
    }
}
