import Foundation
import WatchKit
import WatchConnectivity

@MainActor
enum WatchBackgroundTasks {
    static var connectivity: [WKWatchConnectivityRefreshBackgroundTask] = []
    static func drain(force: Bool = false) {
        let session = WCSession.default
        guard force || (session.activationState == .activated && !session.hasContentPending) else { return }
        let tasks = connectivity; connectivity.removeAll()
        tasks.forEach { $0.setTaskCompletedWithSnapshot(false) }
    }
}

@MainActor
final class StrideWatchDelegate: NSObject, WKApplicationDelegate {
    nonisolated func applicationDidFinishLaunching() {
        Task { @MainActor in _ = WatchLinkClient.shared }
    }
    nonisolated func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        Task { @MainActor in
            for task in backgroundTasks {
                if let connectivity = task as? WKWatchConnectivityRefreshBackgroundTask {
                    WatchBackgroundTasks.connectivity.append(connectivity)
                } else if let snapshot = task as? WKSnapshotRefreshBackgroundTask {
                    snapshot.setTaskCompleted(restoredDefaultState: true, estimatedSnapshotExpiration: .distantFuture, userInfo: nil)
                } else { task.setTaskCompletedWithSnapshot(false) }
            }
            WatchBackgroundTasks.drain()
        }
    }
}
