import Foundation

enum BlockActivity: String, Codable, CaseIterable {
    case run, walk, warmup, cooldown, other
}

extension TrainingBlock {
    /// Older packages remain usable; ambiguous instructions are never treated as running.
    var resolvedActivity: BlockActivity {
        if let activity { return activity }
        let name = title.lowercased().replacingOccurrences(of: "-", with: " ")
        if name.contains("cool down") || name.contains("cooldown") { return .cooldown }
        if name.contains("warm up") || name.contains("warmup") { return .warmup }
        if name.contains("walk") || name.contains("recover") || name.contains("rest") { return .walk }
        let words = name.split { !$0.isLetter }
        if words.contains("run") || words.contains("running") || words.contains("jog") { return .run }
        return .other
    }
}

struct BlockResult: Codable, Identifiable {
    var id: UUID
    var title: String
    var activity: BlockActivity
    var completed: Bool
    var skipped: Bool
    var elapsedSeconds: Double
    var distanceMeters: Double?
    /// Distances are sampled or estimated, never exact GPS crossing measurements.
    var distanceSource: String?
}

extension PlannedSession {
    static func isValidStartTime(_ value: String) -> Bool {
        let parts = value.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, parts.allSatisfy({ $0.count == 2 && $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let hour = Int(parts[0]), let minute = Int(parts[1]) else { return false }
        return (0..<24).contains(hour) && (0..<60).contains(minute)
    }
    var intendedStartDate: Date {
        guard let plannedStartTime, Self.isValidStartTime(plannedStartTime) else { return scheduledDate }
        let parts = plannedStartTime.split(separator: ":")
        return Calendar.current.date(bySettingHour: Int(parts[0])!, minute: Int(parts[1])!, second: 0, of: scheduledDate) ?? scheduledDate
    }
    var scheduleLabel: String {
        scheduledDate.formatted(date: .abbreviated, time: .omitted) + (plannedStartTime.map { " · \($0)" } ?? "")
    }
}

/// Explicit user confirmation changes completion only, never measured block results.
extension RunRecord {
    mutating func confirmCooldownCompletion() {
        finished = true; completionReason = "runner_confirmed_final_cooldown"
    }
}

/// Export wrapper preserves old stored records while emitting explicit nulls for unavailable metrics.
struct CoachingRunExport: Encodable {
    let record: RunRecord
    func encode(to encoder: Encoder) throws {
        var coachingRecord = record.withoutRoute
        coachingRecord.heartRateSamples = nil; coachingRecord.heartRateActiveWindows = nil
        try coachingRecord.encode(to: encoder)
        var c = encoder.container(keyedBy: ExportKey.self)
        try c.encode(record.blocks, forKey: ExportKey("blocks"))
        try c.encode(record.runBlockDistanceMeters, forKey: ExportKey("runBlockDistanceMeters"))
        try c.encode(record.runBlockElapsedSeconds, forKey: ExportKey("runBlockElapsedSeconds"))
        try c.encode(record.heartRateAverageBPM, forKey: ExportKey("heartRateAverageBPM"))
        try c.encode(record.heartRateMaxBPM, forKey: ExportKey("heartRateMaxBPM"))
        try c.encode(record.resolvedHeartRateStatus, forKey: ExportKey("heartRateStatus"))
        try c.encode(record.heartRateSamples?.count, forKey: ExportKey("heartRateSampleCount"))
        try c.encode(record.elevationGainMeters, forKey: ExportKey("elevationGainMeters"))
        try c.encode(record.audioClipsCutOff, forKey: ExportKey("audioClipsCutOff"))
    }
}
struct ExportKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }
    init(_ string: String) { stringValue = string }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { return nil }
}

struct CoachingHistoryExport: Encodable {
    var schemaVersion = 2
    var goal: TrainingGoal?
    var runs: [RunRecord]
    var reportedRuns: [ReportedRun] = []
    var healthWorkouts: [HealthWorkoutRecord] = []
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: ExportKey.self)
        try c.encode(schemaVersion, forKey: ExportKey("schemaVersion"))
        try c.encode(goal, forKey: ExportKey("goal"))
        try c.encode(runs.map { CoachingRunExport(record: $0) }, forKey: ExportKey("runs"))
        try c.encode(reportedRuns, forKey: ExportKey("reportedRuns"))
        try c.encode(healthWorkouts, forKey: ExportKey("healthWorkouts"))
    }
}

struct RunningTotals {
    let elapsedSeconds: Double?
    let distanceMeters: Double?
    init(blocks: [BlockResult]?) {
        guard let running = blocks?.filter({ $0.activity == .run }), !running.isEmpty else {
            elapsedSeconds = nil; distanceMeters = nil; return
        }
        elapsedSeconds = running.reduce(0) { $0 + $1.elapsedSeconds }
        if running.filter({ $0.elapsedSeconds > 0 }).allSatisfy({ $0.distanceMeters != nil }) {
            distanceMeters = running.reduce(0) { $0 + ($1.distanceMeters ?? 0) }
        } else { distanceMeters = nil }
    }
}
