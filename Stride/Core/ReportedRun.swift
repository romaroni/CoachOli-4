import Foundation

enum ReportedRunStatus: String, Codable, CaseIterable { case completed, endedEarly }
struct ReportedRun: Codable, Identifiable {
    var id: UUID = UUID()
    var sessionID: UUID?
    var title: String
    var date: Date
    var status: ReportedRunStatus
    var elapsedSeconds: Double?
    var distanceMeters: Double?
    var effort: Int?
    var notes: String
    var source: String { "manually_reported" }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: ExportKey.self)
        try c.encode(id, forKey: ExportKey("id"))
        try c.encode(sessionID, forKey: ExportKey("sessionID"))
        try c.encode(title, forKey: ExportKey("title"))
        try c.encode(date, forKey: ExportKey("date"))
        try c.encode(status, forKey: ExportKey("status"))
        try c.encode(elapsedSeconds, forKey: ExportKey("elapsedSeconds"))
        try c.encode(distanceMeters, forKey: ExportKey("distanceMeters"))
        try c.encode(effort, forKey: ExportKey("effort"))
        try c.encode(notes, forKey: ExportKey("notes"))
        try c.encode(source, forKey: ExportKey("source"))
    }

    func validated() throws -> ReportedRun {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, title.count <= 200,
              date.timeIntervalSince1970.isFinite, notes.count <= 10000 else { throw PlanError.invalid("Enter a run name and valid date.") }
        if let elapsedSeconds, !elapsedSeconds.isFinite || elapsedSeconds <= 0 || elapsedSeconds > 86400 {
            throw PlanError.invalid("Duration must be greater than zero and at most 24 hours, or left blank.")
        }
        if let distanceMeters, !distanceMeters.isFinite || distanceMeters <= 0 || distanceMeters > 1000000 {
            throw PlanError.invalid("Distance must be greater than zero and at most 1,000 km, or left blank.")
        }
        if let effort, !(1...10).contains(effort) { throw PlanError.invalid("Effort must be 1–10 or left blank.") }
        return self
    }
}
