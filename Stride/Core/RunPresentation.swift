import Foundation

struct ActivityStation: Identifiable {
    let activity: BlockActivity
    let title: String
    let count: Int
    var id: String { activity.rawValue }
}
enum RunPresentation {
    /// Contiguous cue fragments represent one activity bout, not separate runs.
    static func stations(for blocks: [TrainingBlock]) -> [ActivityStation] {
        let labels: [(BlockActivity, String)] = [(.warmup,"Warm-up"),(.run,"Run"),(.walk,"Walk breaks"),(.cooldown,"Cool-down"),(.other,"Other")]
        var bouts: [BlockActivity] = []
        for block in blocks where bouts.last != block.resolvedActivity { bouts.append(block.resolvedActivity) }
        return labels.compactMap { activity, title in
            let count = bouts.filter { $0 == activity }.count
            return count > 0 ? ActivityStation(activity: activity, title: title, count: count) : nil
        }
    }
    static func scheduled(sessions: [PlannedSession], history: [RunRecord], reported: [ReportedRun] = []) -> [PlannedSession] {
        let recorded = Set(history.map(\.sessionID) + reported.compactMap(\.sessionID))
        return sessions.filter { !recorded.contains($0.id) }
    }
}
