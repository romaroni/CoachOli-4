import Foundation

enum HealthActivity: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case running, walking
    var id: String { rawValue }
    var title: String { self == .running ? "Run" : "Walk" }
}
/// Separate from coached RunRecord: Health cannot restore planned blocks, effort, notes or completion against a plan.
struct HealthWorkoutRecord: Codable, Identifiable, Sendable {
    var id: UUID // exact HKWorkout UUID
    var startedAt: Date
    var endedAt: Date
    var durationSeconds: Double
    var distanceMeters: Double?
    var activity: HealthActivity
    var sourceName: String
    var sourceBundleIdentifier: String
    var recoveredCoachOli: Bool
    var userEntered: Bool? = nil
    var heartRateAverageBPM: Double?
    var heartRateMaxBPM: Double?
    var heartRateNote: String?
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: ExportKey.self)
        try c.encode(id, forKey: ExportKey("id"))
        try c.encode(startedAt, forKey: ExportKey("startedAt")); try c.encode(endedAt, forKey: ExportKey("endedAt"))
        try c.encode(durationSeconds, forKey: ExportKey("durationSeconds")); try c.encode(distanceMeters, forKey: ExportKey("distanceMeters"))
        try c.encode(activity, forKey: ExportKey("activity")); try c.encode(sourceName, forKey: ExportKey("sourceName"))
        try c.encode(sourceBundleIdentifier, forKey: ExportKey("sourceBundleIdentifier"))
        try c.encode(recoveredCoachOli, forKey: ExportKey("recoveredCoachOli"))
        try c.encode(userEntered, forKey: ExportKey("userEntered"))
        try c.encode(heartRateAverageBPM, forKey: ExportKey("heartRateAverageBPM"))
        try c.encode(heartRateMaxBPM, forKey: ExportKey("heartRateMaxBPM")); try c.encode(heartRateNote, forKey: ExportKey("heartRateNote"))
    }
    var valid: Bool {
        startedAt.timeIntervalSince1970.isFinite && endedAt.timeIntervalSince1970.isFinite && endedAt >= startedAt &&
        durationSeconds.isFinite && durationSeconds >= 0 &&
        (distanceMeters.map { $0.isFinite && $0 >= 0 } ?? true)
    }
}
enum HealthHistoryRules {
    static func isCoachOli(name: String, bundle: String, currentBundle: String) -> Bool {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return (!currentBundle.isEmpty && bundle == currentBundle) || ["coach oli", "coacholi", "stride"].contains(normalized)
    }
    static func alreadyImported(_ record: HealthWorkoutRecord, health: [HealthWorkoutRecord], native: [RunRecord]) -> Bool {
        health.contains { $0.id == record.id } || native.contains { $0.healthWorkoutID == record.id }
    }
    static func possibleOverlap(_ record: HealthWorkoutRecord, native: [RunRecord], reported: [ReportedRun]) -> Bool {
        // Flag only; never automatically merge measurements or invent a session link from timestamps.
        native.contains { abs($0.startedAt.timeIntervalSince(record.startedAt)) <= 120 && abs($0.endedAt.timeIntervalSince(record.endedAt)) <= 120 } ||
        reported.contains { Calendar.current.isDate($0.date, inSameDayAs: record.startedAt) }
    }
    static func newRecords(_ records: [HealthWorkoutRecord], health: [HealthWorkoutRecord], native: [RunRecord]) -> [HealthWorkoutRecord] {
        var ids = Set(health.map(\.id) + native.compactMap(\.healthWorkoutID))
        return records.filter { $0.valid && ids.insert($0.id).inserted }
    }
    static func eligibleTotals(_ health: [HealthWorkoutRecord], native: [RunRecord], activity: HealthActivity = .running) -> (count: Int, meters: Double, seconds: Double, unknownDistances: Int) {
        var ids = Set<UUID>()
        let nativeIDs = Set(native.compactMap(\.healthWorkoutID))
        let records = health.filter { $0.valid && $0.activity == activity && !nativeIDs.contains($0.id) && ids.insert($0.id).inserted }
        return (records.count, records.compactMap(\.distanceMeters).reduce(0,+), records.reduce(0) { $0 + $1.durationSeconds }, records.filter { $0.distanceMeters == nil }.count)
    }
}
struct HistoryObservation: Identifiable {
    let id: String
    let date: Date
    let distance: Double?
    let seconds: Double
    let hasHeartRate: Bool
}
struct HistoryMonth: Identifiable {
    let start: Date
    let count: Int
    let meters: Double
    let seconds: Double
    let unknownDistanceCount: Int
    var id: Date { start }
}
enum HealthHistoryInsights {
    static func observations(health: [HealthWorkoutRecord], native: [RunRecord], activity: HealthActivity) -> [HistoryObservation] {
        var ids = Set<UUID>()
        let nativeIDs = Set(native.compactMap(\.healthWorkoutID))
        let imported = health.filter { $0.valid && $0.activity == activity && !nativeIDs.contains($0.id) && ids.insert($0.id).inserted }.map {
            HistoryObservation(id: "health-" + $0.id.uuidString, date: $0.startedAt, distance: $0.distanceMeters, seconds: $0.durationSeconds, hasHeartRate: $0.heartRateAverageBPM != nil || $0.heartRateMaxBPM != nil)
        }
        guard activity == .running else { return imported }
        return imported + native.map { HistoryObservation(id: "coach-" + $0.id.uuidString, date: $0.startedAt, distance: $0.distanceMeters, seconds: $0.elapsedSeconds, hasHeartRate: $0.heartRateAverageBPM != nil || $0.heartRateMaxBPM != nil) }
    }
    static func months(_ observations: [HistoryObservation], calendar: Calendar = .current) -> [HistoryMonth] {
        let groups = Dictionary(grouping: observations) { calendar.dateInterval(of: .month, for: $0.date)?.start ?? calendar.startOfDay(for: $0.date) }
        return groups.map { date, records in
            HistoryMonth(start: date, count: records.count, meters: records.compactMap(\.distance).reduce(0,+), seconds: records.reduce(0) { $0 + $1.seconds }, unknownDistanceCount: records.filter { $0.distance == nil }.count)
        }.sorted { $0.start > $1.start }
    }
}
