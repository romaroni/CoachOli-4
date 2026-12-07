import Foundation

/// Each interval has equal weight. Its own time/distance target supplies partial progress.
enum SessionProgress {
    static func fraction(blockCount: Int, blockIndex: Int, elapsed: Double,
                         duration: Double?, distance: Double, targetDistance: Double?) -> Double {
        guard blockCount > 0 else { return 0 }
        let index = max(0, min(blockIndex, blockCount))
        if index == blockCount { return 1 }
        let partial: Double
        if let duration, duration.isFinite, duration > 0 {
            partial = elapsed.isFinite ? elapsed / duration : 0
        } else if let targetDistance, targetDistance.isFinite, targetDistance > 0 {
            partial = distance.isFinite ? distance / targetDistance : 0
        } else { partial = 0 }
        return (Double(index) + min(1, max(0, partial))) / Double(blockCount)
    }
}
