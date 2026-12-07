import SwiftUI

struct StrideSettingsView: View {
    @EnvironmentObject private var runner: SessionRunner
    @AppStorage("duckMusic") private var duckMusic = true
    @State private var editingGoal = false
    var body: some View {
        List {
            Section {
                NavigationLink { AgentView() } label: { Label("From Olivia", systemImage: "tray.and.arrow.down") }
                Text("Bring in sessions, your plan, and Olivia’s latest review. Share your progress back.").font(.footnote)
            }
            Section("Apple Health") {
                NavigationLink { HealthRecoveryView() } label: { Label("Recover runs / import Health history", systemImage: "heart.text.square") }
                NavigationLink { HealthHistoryView() } label: { Label("History and insights", systemImage: "chart.bar") }
            }
            HeartRateSettingsSection()
            Section("Music") {
                Toggle("Lower music during guidance", isOn: $duckMusic).disabled(runner.active)
                    .onChange(of: duckMusic) { _, value in runner.audio.duckMusic = value }
            }
            Section("Training") {
                Button("Your goal") { editingGoal = true }
                NavigationLink { AudioLibraryView() } label: { Label("Audio files", systemImage: "waveform") }
            }
            Section { NavigationLink { StrideDiagnosticsView() } label: { Label("Help & diagnostics", systemImage: "questionmark.circle") } }
        }.athleteTabContent().oliviaSurface().navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $editingGoal) { GoalEditor() }
    }
}
struct StrideDiagnosticsView: View {
    @EnvironmentObject private var runner: SessionRunner
    @EnvironmentObject private var watchLink: PhoneWatchLink
    @EnvironmentObject private var store: AppStore
    @State private var historyURL: URL?
    @State private var planURL: URL?
    var body: some View {
        List {
            Section("Apple Watch") {
                Text(watchLink.status)
                Text("For installation or signing issues, use WATCH_INSTALL_DIAGNOSTICS.md and Scripts/check_watch_install.py from the project download.")
            }
            Section("Heart rate diagnostics") { Text(runner.heartRateDiagnostic).font(.footnote) }
            Section("Live Activity") { Text(runner.liveActivityStatus.isEmpty ? "Starts with your run." : runner.liveActivityStatus) }
            Section("Audio") {
                Text("Start Spotify before a run. Guidance mixes with music. Lowering applies for the whole file, including any silence inside it.")
                Text("Use a session ZIP containing session.json and audio files under audio/. Clip assignments are reviewed before import. No test tones are included.")
            }
            Section("Files and coaching") {
                Text("Olivia/Muse generates session ZIPs and plan/review JSON using the supplied schemas. Nothing uploads automatically. Prepare a request in From Olivia to share your current goal, plan and history with the coach.")
                Button("Prepare history export") { historyURL = store.exportHistory() }
                if let historyURL { ShareLink("Share history", item: historyURL) }
                Button("Prepare plan export") { planURL = store.exportPlan() }
                if let planURL { ShareLink("Share plan", item: planURL) }
            }
            Section("Season") { Text("Race stations show the four NYRR dates supplied in your interface brief for 2027. Recorded-run stations come only from this phone’s saved history; a past date alone does not mark an event completed.") }
        }.oliviaSurface().navigationTitle("Help & diagnostics").navigationBarTitleDisplayMode(.inline)
    }
}
struct OliviaReviewScreen: View {
    @EnvironmentObject private var runner: SessionRunner
    @State private var presentedMessage: CoachMessage?
    @EnvironmentObject private var store: AppStore
    var body: some View {
        NavigationStack {
            List {
                Section("Your goal") {
                    if let goal = store.data.goal {
                        Text("\(goal.distanceKM.formatted()) km").font(.largeTitle.bold())
                        Text(goal.targetDate.formatted(date: .complete, time: .omitted)).font(.headline)
                        Text(goal.title)
                    } else { Text("Your goal will appear here when you set it or import your plan.") }
                }
                if let review = store.data.coachReview {
                    Section("Objectives") {
                        ForEach(Array(review.objectives.enumerated()), id: \.offset) { index, objective in
                            HStack(alignment: .top, spacing: 12) {
                                Text(String(format: "%02d", index + 1)).font(.caption.bold()).foregroundStyle(OliviaTheme.olive)
                                Text(objective)
                            }
                        }
                    }
                    Section("Olivia’s latest review") {
                        Text(review.createdAt.formatted(date: .abbreviated, time: .omitted)).font(.caption.bold())
                        Text(review.performanceSummary.isEmpty ? "No summary yet." : review.performanceSummary)
                    }
                    Section("Run assessments") {
                        ForEach(review.sessions, id: \.runID) { assessment in
                            DisclosureGroup {
                                Text(assessment.assessment)
                            } label: {
                                Text(store.data.history.first(where: { $0.id == assessment.runID })?.title ?? (store.data.reportedHistory ?? []).first(where: { $0.id == assessment.runID })?.title ?? "Run assessment")
                            }
                        }
                    }
                } else {
                    Section { Text("Your coach’s review and objectives will appear here.") }
                }
                Section("Olivia’s messages") {
                    let messages = (store.data.coachMessages ?? []).filter { $0.isAvailable(at: Date()) }.sorted { $0.createdAt > $1.createdAt }
                    if messages.isEmpty { Text("Olivia’s notes and post-run recaps will appear here when imported.") }
                    ForEach(messages) { message in
                        Button { presentedMessage = message } label: {
                            HStack { CoachAvatar(size: 28); VStack(alignment: .leading) { Text(message.title).font(.headline); Text(message.text).font(.caption).lineLimit(2) }; Spacer(); Image(systemName: "play.circle") }
                        }.disabled(runner.active)
                    }
                }
                Section("Your reflections") {
                    let reflections = store.data.history.filter { !$0.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                    if reflections.isEmpty { Text("Notes you save after your runs will appear here.") }
                    ForEach(reflections.sorted { $0.startedAt > $1.startedAt }) { run in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(run.title).font(.headline)
                            Text(run.notes)
                        }
                    }
                }
            }.athleteTabContent().oliviaSurface().navigationTitle("Olivia").navigationBarTitleDisplayMode(.inline)
                .fullScreenCover(item: $presentedMessage) { CoachMessagePlayer(message: $0) }
        }
    }
}

struct HeartRateSettingsSection: View {
    @EnvironmentObject private var runner: SessionRunner
    @EnvironmentObject private var store: AppStore
    @State private var accessMessage: String?
    @State private var requesting = false
    private var latest: RunRecord? { store.data.history.max { $0.startedAt < $1.startedAt } }
    var body: some View {
        Section("Heart rate") {
            Text(latest?.resolvedHeartRateStatus.explanation ?? "Heart rate: no run diagnostic yet; read permission cannot be verified.")
            Text("Review Heart Rate access in Health → your profile → Apps and Services → Coach Oli, and Health access on your Watch. Timestamped Watch measurements transfer automatically; keep both apps updated.").font(.footnote)
            Button("Review Health access") {
                requesting = true
                Task {
                    do {
                        try await runner.requestHealthAccess()
                        accessMessage = "Health access request finished. Read permission is private; this does not confirm that heart-rate data is enabled."
                    } catch { accessMessage = error.localizedDescription }
                    requesting = false
                }
            }.disabled(runner.state != .idle || requesting)
            if let accessMessage { Text(accessMessage).font(.footnote) }
        }
    }
}
