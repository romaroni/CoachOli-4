import Foundation

struct CalendarDayCell: Identifiable {
    let id: String
    let date: Date?
}
enum CalendarMonth {
    /// Capture values and identities together. Views never subscript a recomputed date array.
    static func cells(containing date: Date, calendar: Calendar = .current) -> [CalendarDayCell] {
        guard let start = calendar.dateInterval(of: .month, for: date)?.start,
              let days = calendar.range(of: .day, in: .month, for: start) else { return [] }
        let offset = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let prefix = String(start.timeIntervalSinceReferenceDate)
        var result = (0..<offset).map { CalendarDayCell(id: prefix + "-blank-\($0)", date: nil) }
        result += days.compactMap { day in
            calendar.date(byAdding: .day, value: day - 1, to: start).map {
                CalendarDayCell(id: prefix + "-day-\(day)", date: $0)
            }
        }
        return result
    }
    static func weekdays(calendar: Calendar = .current) -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        guard !symbols.isEmpty else { return [] }
        let offset = (calendar.firstWeekday - 1 + symbols.count) % symbols.count
        return Array(symbols[offset...]) + Array(symbols[..<offset])
    }
}
