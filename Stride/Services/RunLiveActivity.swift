import ActivityKit
import Foundation

@MainActor
final class RunLiveActivity {
    private var activity: Activity<RunActivityAttributes>?
    private var pending: RunActivityAttributes.ContentState?
    private var draining = false
    private var lastUpdate = Date.distantPast
    private var ending = false
    var status = ""

    init() {
        // A recovered workout is a summary, never silently resumed as a running activity.
        for abandoned in Activity<RunActivityAttributes>.activities {
            Task { await abandoned.end(nil, dismissalPolicy: .immediate) }
        }
    }
    func start(title: String, state: RunActivityAttributes.ContentState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            status = "Live Activities are disabled. Enable them for Coach Oli in iPhone Settings."; return
        }
        do {
            ending = false
            activity = try Activity.request(attributes: RunActivityAttributes(runID: UUID(), title: String(title.prefix(120))),
                content: ActivityContent(state: state, staleDate: Date().addingTimeInterval(30)), pushType: nil)
            lastUpdate = Date(); status = "Live Activity started"
        } catch { status = "Live Activity unavailable: \(error.localizedDescription)" }
    }
    func update(_ state: RunActivityAttributes.ContentState, force: Bool = false) {
        guard activity != nil, !ending, force || Date().timeIntervalSince(lastUpdate) >= 5 else { return }
        lastUpdate = Date(); pending = state
        guard !draining else { return }
        draining = true
        Task {
            while let newest = pending, let activity, !ending {
                pending = nil
                await activity.update(ActivityContent(state: newest,
                    staleDate: newest.phase == "Running" ? Date().addingTimeInterval(30) : nil))
            }
            draining = false
        }
    }
    func end(_ state: RunActivityAttributes.ContentState) {
        guard let activity else { return }
        ending = true; pending = nil; self.activity = nil
        Task {
            await activity.end(ActivityContent(state: state, staleDate: nil),
                dismissalPolicy: .after(Date().addingTimeInterval(60)))
        }
    }
}
