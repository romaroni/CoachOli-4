import Foundation

enum TrainingCalendar {
    static var monday: Calendar { var c = Calendar.current; c.firstWeekday = 2; c.minimumDaysInFirstWeek = 4; return c }
    static func week(containing date: Date, calendar: Calendar = monday) -> DateInterval {
        calendar.dateInterval(of: .weekOfYear, for: date) ?? DateInterval(start: calendar.startOfDay(for: date), duration: 7 * 86400)
    }
}
struct SessionTargets {
    let timedSeconds: Double
    let distanceMeters: Double
    let hasTimed: Bool
    let hasDistance: Bool
    init(blocks: [TrainingBlock]) {
        timedSeconds = blocks.compactMap(\.durationSeconds).reduce(0, +)
        distanceMeters = blocks.compactMap(\.distanceMeters).reduce(0, +)
        hasTimed = blocks.contains { $0.durationSeconds != nil }
        hasDistance = blocks.contains { $0.distanceMeters != nil }
    }
    var label: String {
        var items: [String] = []
        if hasTimed { items.append(clockText(timedSeconds) + (hasDistance ? " timed" : " total")) }
        if hasDistance { items.append(String(format: "%.2f km", distanceMeters / 1000) + (hasTimed ? " distance blocks" : " total")) }
        return items.joined(separator: " · ")
    }
}
struct DashboardWeek {
    let dates: [Date]
    let planned: [PlannedSession]
    let completedIDs: Set<UUID>
    let distanceMeters: Double
    var completedCount: Int { planned.filter { completedIDs.contains($0.id) }.count }
    init(now: Date, sessions: [PlannedSession], history: [RunRecord], reported: [ReportedRun], calendar: Calendar = TrainingCalendar.monday) {
        let week = TrainingCalendar.week(containing: now, calendar: calendar)
        dates = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: week.start) }
        planned = sessions.filter { $0.scheduledDate >= week.start && $0.scheduledDate < week.end }
        completedIDs = Set(history.filter(\.finished).map(\.sessionID) + reported.filter { $0.status == .completed }.compactMap(\.sessionID))
        distanceMeters = history.filter { $0.finished && $0.startedAt >= week.start && $0.startedAt < week.end }.reduce(0) { $0 + $1.distanceMeters }
    }
}
enum GoalMilestone {
    static func current(goal: TrainingGoal?, now: Date, seen: Set<String>, calendar: Calendar = .current) -> (key: String, text: String)? {
        guard let goal else { return nil }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: goal.targetDate)).day ?? -1
        let prefix = String(goal.targetDate.timeIntervalSince1970)
        if (0...7).contains(days), !seen.contains(prefix + "-goal-week") { return (prefix + "-goal-week", days == 0 ? "Your goal day is here." : "Your goal week is here.") }
        if [90,60,30,14].contains(days), !seen.contains(prefix + "-days-\(days)") { return (prefix + "-days-\(days)", "\(days) days to your goal.") }
        return nil
    }
}
