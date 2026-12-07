import SwiftUI

@main
@MainActor
struct StrideApp: App {
    @StateObject private var store: AppStore
    @StateObject private var runner: SessionRunner
    @StateObject private var watchLink: PhoneWatchLink

    init() {
        let store = AppStore()
        let runner = SessionRunner()
        let watchLink = PhoneWatchLink(store: store, runner: runner)
        _store = StateObject(wrappedValue: store)
        _runner = StateObject(wrappedValue: runner)
        _watchLink = StateObject(wrappedValue: watchLink)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store).environmentObject(runner).environmentObject(runner.audio)
                .environmentObject(watchLink)
                .tint(OliviaTheme.olive)
                .preferredColorScheme(.dark)
        }
    }
}
