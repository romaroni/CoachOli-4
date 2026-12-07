import ActivityKit
import Foundation

struct RunActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var phase: String
        var blockTitle: String
        var blockNumber: Int
        var blockCount: Int
        var progress: Double
        var elapsedSeconds: Double
        var distanceMeters: Double
        var updatedAt: Date
        var percent: Int { Int((min(1, max(0, progress)) * 100).rounded(.down)) }
    }
    var runID: UUID
    var title: String
}
