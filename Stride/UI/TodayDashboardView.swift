import SwiftUI

struct TodayDashboard: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var runner: SessionRunner
    @EnvironmentObject private var audio: AudioService
    @Binding var showRun: Bool
    @State private var presentedMessage: CoachMessage?
    private var next: PlannedSession? {
        RunPresentation.scheduled(sessions: store.data.sessions, history: store.data.history, reported: store.data.reportedHistory ?? [])
            .filter { $0.scheduledDate >= Calendar.current.startOfDay(for: Date()) }
            .min { $0.intendedStartDate < $1.intendedStartDate }
    }
    private var week: DashboardWeek { DashboardWeek(now: Date(), sessions: store.data.sessions, history: store.data.history, reported: store.data.reportedHistory ?? []) }
    private var last: RunRecord? { store.data.history.filter(\.finished).max { $0.startedAt < $1.startedAt } }
    private var restNote: CoachMessage? {
        guard !store.data.sessions.contains(where: { Calendar.current.isDateInToday($0.scheduledDate) }),
              !store.data.history.contains(where: { Calendar.current.isDateInToday($0.startedAt) }),
              !(store.data.reportedHistory ?? []).contains(where: { Calendar.current.isDateInToday($0.date) }) else { return nil }
        return (store.data.coachMessages ?? []).filter { $0.kind == .restDay && $0.isAvailable(at: Date()) }.max { $0.createdAt < $1.createdAt }
    }
    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 60)) { _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        StoreErrorNotice()
                        if let session = next { nextCard(session) }
                        else {
                            HStack(alignment: .top, spacing: 12) {
                                CoachAvatar(size: 38)
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("No session scheduled.").font(.headline)
                                    Text("Your next session will appear here when Olivia sends it.").font(.subheadline).foregroundStyle(OliviaTheme.peach)
                                    NavigationLink { AgentView() } label: { Label("Import a session", systemImage: "tray.and.arrow.down") }
                                }
                            }
                        }
                        if let note = restNote {
                            Button { presentedMessage = note } label: { Label("Play today’s note", systemImage: "play.circle.fill") }
                                .disabled(runner.active)
                        }
                        weekSection
                        if let record = last { lastCard(record) }
                        if let goal = store.data.goal { goalLine(goal) }
                    }.padding(18)
                }.athleteTabContent().oliviaSurface()
            }
            .navigationTitle("COACH OLI").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { CoachAvatar(size: 24) }
                ToolbarItem(placement: .topBarTrailing) { NavigationLink { StrideSettingsView() } label: { Image(systemName: "gearshape") }.accessibilityLabel("Settings") }
            }
            .fullScreenCover(item: $presentedMessage) { CoachMessagePlayer(message: $0) }
            .onAppear { showGoalMilestoneIfNeeded() }
        }
    }
    private func nextCard(_ session: PlannedSession) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(relativeDate(session)).font(.caption.bold()).foregroundStyle(OliviaTheme.peach)
            Text(session.title).font(.title2.bold())
            Text(SessionTargets(blocks: session.blocks).label).font(.headline.monospacedDigit())
            RunStationLine(session: session)
            Text(activitySummary(session)).font(.caption).foregroundStyle(OliviaTheme.peach)
            coachNote(session)
            Button {
                runner.start(session, store: store); showRun = runner.state != .idle
            } label: { Label("Start run", systemImage: "play.fill") }.buttonStyle(RunButtonStyle()).disabled(runner.state != .idle)
            NavigationLink { SessionDetail(session: session, showRun: $showRun) } label: { Label("View your run", systemImage: "arrow.right") }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(OliviaTheme.card, in: RoundedRectangle(cornerRadius: 10))
    }
    @ViewBuilder private func coachNote(_ session: PlannedSession) -> some View {
        let note = session.notes.isEmpty ? CoachCopy.todayFallback(session) : session.notes
        if let id = session.briefingAudioID, let url = store.audioURL(id) {
            Button {
                if audio.isPlaying { audio.stop() } else { audio.play(url, purpose: .note) }
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    CoachAvatar()
                    Text(note).font(.subheadline).lineLimit(2).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: audio.isPlaying ? "stop.circle.fill" : "play.circle.fill")
                }.foregroundStyle(OliviaTheme.charcoal)
            }.buttonStyle(.plain).disabled(runner.active).accessibilityLabel("Play Olivia’s briefing. " + note)
        } else {
            HStack(alignment: .top, spacing: 10) { CoachAvatar(); Text(note).font(.subheadline).lineLimit(2) }
        }
    }
    private var weekSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("THIS WEEK").font(.caption.bold()).tracking(1)
            HStack(spacing: 0) {
                ForEach(week.dates, id: \.self) { date in
                    let sessions = week.planned.filter { Calendar.current.isDate($0.scheduledDate, inSameDayAs: date) }
                    let done = !sessions.isEmpty && sessions.allSatisfy { week.completedIDs.contains($0.id) }
                    VStack(spacing: 7) {
                        Text(date.formatted(.dateTime.weekday(.narrow))).font(.caption.bold())
                        Circle().fill(done ? OliviaTheme.charcoal : sessions.isEmpty ? Color.clear : OliviaTheme.olive)
                            .frame(width: 13, height: 13).overlay(Circle().stroke(OliviaTheme.charcoal.opacity(0.7), lineWidth: sessions.isEmpty ? 1 : 0))
                        Text(date.formatted(.dateTime.day())).font(.caption2)
                    }.frame(maxWidth: .infinity).padding(.vertical, 6)
                        .background(Calendar.current.isDateInToday(date) ? OliviaTheme.card : .clear, in: RoundedRectangle(cornerRadius: 4))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(date.formatted(date: .complete, time: .omitted)), \(sessions.isEmpty ? "rest" : done ? "completed" : sessions.contains(where: { $0.id == next?.id }) ? "next run" : "scheduled")")
                }
            }
            Text("\(week.completedCount) of \(week.planned.count) sessions done · \(String(format: "%.2f", week.distanceMeters / 1000)) recorded km")
                .font(.subheadline).foregroundStyle(OliviaTheme.peach)
        }
    }
    private func lastCard(_ run: RunRecord) -> some View {
        NavigationLink { RunHistoryDetail(record: run) } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text("LAST RUN").font(.caption.bold()).tracking(1)
                Text(run.title).font(.headline)
                Text("\(run.startedAt.formatted(date: .abbreviated, time: .omitted)) · \(String(format: "%.2f km", run.distanceMeters / 1000)) · \(clockText(run.elapsedSeconds))")
                    .font(.subheadline)
                Text("Effort \(run.effort)/10 · \(run.completedBlocks) of \(run.plannedBlocks) intervals completed").font(.caption)
                if !run.notes.isEmpty { Text("“\(run.notes)”").font(.subheadline).lineLimit(2) }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(16).background(OliviaTheme.card, in: RoundedRectangle(cornerRadius: 10))
                .foregroundStyle(OliviaTheme.charcoal)
        }.buttonStyle(.plain)
    }
    private func goalLine(_ goal: TrainingGoal) -> some View {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: goal.targetDate)).day ?? 0
        return HStack(spacing: 8) {
            Image(systemName: "flag.checkered")
            Text(goal.title).lineLimit(1)
            Spacer(minLength: 0)
            Text("\(goal.distanceKM.formatted()) km · \(days >= 0 ? "\(days)d" : "date passed")").fixedSize()
        }.font(.caption).foregroundStyle(OliviaTheme.peach)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(goal.title), \(goal.distanceKM.formatted()) kilometres, \(days) days, \(goal.targetDate.formatted(date: .complete, time: .omitted))")
    }
    private func relativeDate(_ session: PlannedSession) -> String {
        let date = session.scheduledDate
        let when = Calendar.current.isDateInToday(date) ? "Today" : Calendar.current.isDateInTomorrow(date) ? "Tomorrow" : date.formatted(.dateTime.weekday(.wide))
        return when + ", " + date.formatted(.dateTime.month(.abbreviated).day()) + (session.plannedStartTime.map { " · " + $0 } ?? "")
    }
    private func activitySummary(_ session: PlannedSession) -> String {
        RunPresentation.stations(for: session.blocks).map { station in
            let targets = SessionTargets(blocks: session.blocks.filter { $0.resolvedActivity == station.activity })
            return "\(station.title) ×\(station.count) · \(targets.label)"
        }.joined(separator: " / ")
    }
    private func showGoalMilestoneIfNeeded() {
        guard runner.state == .idle, let milestone = GoalMilestone.current(goal: store.data.goal, now: Date(), seen: Set(store.data.seenMilestoneKeys ?? [])),
              let goal = store.data.goal else { return }
        if store.update({ $0.seenMilestoneKeys = Array((($0.seenMilestoneKeys ?? []) + [milestone.key]).suffix(100)) }) {
            presentedMessage = CoachMessage(id: UUID(), createdAt: Date(), title: milestone.text, text: "\(goal.distanceKM.formatted()) km · \(goal.targetDate.formatted(date: .complete, time: .omitted))\n\(goal.title)", kind: .milestone, moment: .climb)
        }
    }
}
