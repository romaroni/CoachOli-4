import Foundation

/// Factual copy only. Book recognition is deliberately limited to explicit “Book N” labels;
/// a generic run subtitle is not evidence that a session is a book run.
enum CoachCopy {
    static func bookLabel(in title: String) -> String? {
        let pattern = #"\bBook\s+(?:[0-9]+|One|Two|Three|Four|Five|Six|Seven|Eight|Nine|Ten|Eleven|Twelve)\b"#
        guard let range = title.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else { return nil }
        return String(title[range])
    }
    static func finishOptions(title: String, completed: Bool, distance: Double, elevation: Double?, elapsed: Double, watch: Bool = false) -> [String] {
        guard distance.isFinite, distance > 0 else { return ["\(clockText(elapsed)) recorded."] }
        let km = String(format: "%.2f", distance / 1000)
        if !completed { return ["Short is not nothing. \(km) km.", "Called it at \(km) km. That's data too."] }
        if let book = bookLabel(in: title) {
            return watch ? ["\(book), banked."] : ["\(book), banked.", "\(book). Done and dusted.", "That's \(book), in the book."]
        }
        if !watch, let elevation, elevation.isFinite, elevation > 50 {
            return ["You climbed.", "\(Int(elevation.rounded())) metres up. Counted every one."]
        }
        return watch ? ["\(km) km. Banked.", "Done. \(km) km."] : ["\(km) km. True ones.", "\(km) km, and every one of them yours.", "\(km) km. Banked.", "Done. \(km) km done."]
    }
    static func initialCue(_ session: PlannedSession?) -> String {
        guard let session else { return "No session scheduled." }
        guard let first = session.blocks.first else { return session.title }
        return "\(session.title). First up: \(first.title)." + (first.instruction.isEmpty ? "" : " " + first.instruction)
    }
    static func todayFallback(_ session: PlannedSession) -> String {
        let structure = RunPresentation.stations(for: session.blocks).map { $0.title + ($0.count > 1 ? " ×\($0.count)" : "") }.joined(separator: ", ")
        let time = session.intendedStartDate.formatted(date: .omitted, time: .shortened)
        return "\(SessionTargets(blocks: session.blocks).label) at \(time). \(structure)."
    }
    static func idle(_ session: PlannedSession?, now: Date = Date(), calendar: Calendar = .current) -> String {
        guard let session else { return "Rest day." }
        let date: Date
        if let time = session.plannedStartTime, PlannedSession.isValidStartTime(time) {
            let parts = time.split(separator: ":")
            date = calendar.date(bySettingHour: Int(parts[0])!, minute: Int(parts[1])!, second: 0, of: session.scheduledDate) ?? session.scheduledDate
        } else { date = session.scheduledDate }
        let relative: String
        if calendar.isDate(date, inSameDayAs: now) { relative = "today" }
        else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(date, inSameDayAs: tomorrow) { relative = "tomorrow" }
        else {
            let formatter = DateFormatter(); formatter.calendar = calendar; formatter.timeZone = calendar.timeZone; formatter.dateFormat = "EEE, MMM d"
            relative = formatter.string(from: date)
        }
        let formatter = DateFormatter(); formatter.calendar = calendar; formatter.timeZone = calendar.timeZone; formatter.dateFormat = "HH:mm"
        let shortTitle: String
        if let range = session.title.range(of: #"\bRun\s+[0-9]+\b"#, options: [.regularExpression, .caseInsensitive]) { shortTitle = String(session.title[range]) }
        else { shortTitle = session.title }
        return "\(shortTitle) · \(relative) \(formatter.string(from: date))"
    }
}

/// A reusable bag that also avoids a repeat across refill boundaries.
struct CopyShuffleBag: Codable {
    var remaining: [Int] = []
    var last: Int?
    mutating func next(count: Int) -> Int {
        guard count > 0 else { return 0 }
        remaining = remaining.filter { (0..<count).contains($0) }
        if remaining.isEmpty {
            remaining = Array(0..<count).shuffled()
            if count > 1, remaining.last == last { remaining.swapAt(0, remaining.count - 1) }
        }
        let index = remaining.removeLast(); last = index; return index
    }
}
