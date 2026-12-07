import SwiftUI

struct RunButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(enabled ? Color.white : Color.secondary)
            .background(RoundedRectangle(cornerRadius: 3).fill(enabled ? (configuration.role == .destructive ? OliviaTheme.danger : OliviaTheme.primaryButton).opacity(configuration.isPressed ? 0.65 : 1) : Color.gray.opacity(0.2)))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var runner: SessionRunner
    @State private var showRun = false
    @State private var tabBarHeight: CGFloat = 64
    var body: some View {
        TabView {
            TodayView(showRun: $showRun).tabItem { Label("Today", systemImage: "sun.max") }
            PlanView(showRun: $showRun).tabItem { Label("Plan", systemImage: "calendar") }
            ProgressViewScreen().tabItem { Label("Progress", systemImage: "chart.bar") }
            OliviaReviewScreen().tabItem { Label("Olivia", systemImage: "person.crop.circle") }
        }
        .background(TabBarHeightReader(height: $tabBarHeight).frame(width: 0, height: 0))
        .environment(\.strideTabClearance, tabBarHeight + 16)
        .safeAreaInset(edge: .bottom) {
            if runner.state != .idle {
                Button { showRun = true } label: {
                    HStack {
                        Image(systemName: runner.state == .running ? "figure.run" : "pause.circle")
                        VStack(alignment: .leading) {
                            Text(runner.state == .summary ? "Review your run" : runner.session?.title ?? "Workout").font(.headline)
                            Text(runner.state == .running ? "RUNNING · \(clockText(runner.elapsed))" : runner.message).font(.caption).lineLimit(1)
                        }
                        Spacer(); Image(systemName: "chevron.up")
                    }.padding().background(OliviaTheme.card)
                }.buttonStyle(.plain).accessibilityLabel("Open current workout")
            }
        }
        .toolbarBackground(OliviaTheme.ivory, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .fullScreenCover(isPresented: $showRun) { RunScreen(showRun: $showRun).environment(\.strideTabClearance, 0) }
        .onOpenURL { url in
            if url.scheme == "stride", url.host == "run", runner.state != .idle { showRun = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: .strideOpenRun)) { _ in showRun = true }
        .alert("Coach Oli needs your attention", isPresented: Binding(get: { store.error != nil && !showRun }, set: { if !$0 { store.error = nil } })) {
            Button("OK", role: .cancel) { store.error = nil }
        } message: { Text(store.error ?? "") }
    }
}

struct StoreErrorNotice: View {
    @EnvironmentObject private var store: AppStore
    var body: some View {
        if let error = store.error {
            VStack(alignment: .leading, spacing: 8) {
                Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(OliviaTheme.olive)
                Button("Dismiss message") { store.error = nil }
            }.font(.footnote)
        }
    }
}

struct TodayView: View {
    @Binding var showRun: Bool
    var body: some View { TodayDashboard(showRun: $showRun) }
}

struct MetricTile: View {
    let title: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.caption2.bold()).foregroundStyle(OliviaTheme.charcoal)
            Text(value).font(.title2.bold().monospacedDigit())
        }.frame(maxWidth: .infinity, alignment: .leading).padding(16)
            .background(OliviaTheme.card, in: RoundedRectangle(cornerRadius: 3))
    }
}

struct SessionCard: View {
    let session: PlannedSession
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(session.scheduleLabel).font(.caption).foregroundStyle(OliviaTheme.olive)
            Text(session.title).font(.title2.bold())
            Label("\(session.environment.title) · \(session.blocks.count) intervals", systemImage: session.environment == .outdoor ? "location" : "figure.run.treadmill")
                .font(.subheadline).foregroundStyle(OliviaTheme.charcoal)
            if !session.notes.isEmpty { Text(session.notes).font(.subheadline).foregroundStyle(OliviaTheme.charcoal) }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
            .background(OliviaTheme.card, in: RoundedRectangle(cornerRadius: 3))
    }
}

func newSession() -> PlannedSession {
    PlannedSession(title: "New run", scheduledDate: Date(), environment: .outdoor,
                   blocks: [TrainingBlock(title: "Warm up", durationSeconds: 300),
                            TrainingBlock(title: "Run", durationSeconds: 1200),
                            TrainingBlock(title: "Cool down", durationSeconds: 300)])
}

struct ProgressViewScreen: View {
    @State private var addingEarlierRun = false
    @EnvironmentObject private var store: AppStore
    private var healthTotals: (count: Int, meters: Double, seconds: Double, unknownDistances: Int) {
        HealthHistoryRules.eligibleTotals(store.data.healthWorkouts ?? [], native: store.data.history)
    }
    private var recordedTime: String {
        let seconds = store.data.history.reduce(0) { $0 + $1.elapsedSeconds } + (store.data.reportedHistory ?? []).compactMap(\.elapsedSeconds).reduce(0,+) + healthTotals.seconds
        return seconds > 8640000 ? String(format: "%.1f h", seconds / 3600) : clockText(seconds)
    }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        MetricTile(title: "RUN DISTANCE", value: String(format: "%.1f km", (store.data.history.reduce(0) { $0 + $1.distanceMeters } + (store.data.reportedHistory ?? []).compactMap(\.distanceMeters).reduce(0, +) + healthTotals.meters) / 1000))
                        MetricTile(title: "RECORDED TIME", value: recordedTime)
                    }.listRowInsets(EdgeInsets())
                }
                Section("Your season") { SeasonLine(history: store.data.history, goal: store.data.goal, reported: store.data.reportedHistory ?? []) }
                Section("Earlier runs · manually reported") {
                    Button("Add earlier run", systemImage: "plus") { addingEarlierRun = true }
                    ForEach((store.data.reportedHistory ?? []).sorted { $0.date > $1.date }) { run in
                        NavigationLink { ReportedRunDetail(record: run) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(run.title).font(.headline)
                                Text("\(run.date.formatted(date: .abbreviated, time: .omitted)) · \(run.status == .completed ? "Completed" : "Ended early")").font(.caption)
                                Text("Manually reported").font(.caption.bold())
                            }
                        }
                    }
                    Text("Totals include known measurements only.").font(.caption)
                }
                Section("Apple Health history") {
                    NavigationLink { HealthRecoveryView() } label: { Label("Recover runs / import history", systemImage: "heart.text.square") }
                    NavigationLink { HealthHistoryView() } label: { Label("History and insights", systemImage: "chart.bar") }
                    Text("Totals include imported running workouts; walking stays separate. Imported workouts do not imply a coached plan was completed.").font(.caption)
                    ForEach((store.data.healthWorkouts ?? []).filter { $0.recoveredCoachOli }.sorted { $0.startedAt > $1.startedAt }) { record in
                        NavigationLink { HealthWorkoutDetail(record: record) } label: { HealthWorkoutRow(record: record) }
                    }
                }
                Section("Run history") {
                    if store.data.history.isEmpty { Text("Your saved runs will appear here.") }
                    ForEach(store.data.history.sorted { $0.startedAt > $1.startedAt }) { record in
                        NavigationLink { RunHistoryDetail(record: record) } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(record.title).font(.headline)
                                Text("\(record.startedAt.formatted(date: .abbreviated, time: .omitted)) · \(clockText(record.elapsedSeconds)) · \(String(format: "%.2f km", record.distanceMeters / 1000))")
                                    .font(.caption)
                                if !record.finished { Text("Ended early").font(.caption.bold()) }
                            }
                        }
                    }
                }
            }.athleteTabContent().oliviaSurface().navigationTitle("Progress").navigationBarTitleDisplayMode(.inline)
                .sheet(isPresented: $addingEarlierRun) { ReportedRunEditor() }
        }
    }
}
