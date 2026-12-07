import SwiftUI
import UniformTypeIdentifiers

struct PlanDraft: Identifiable { let id = UUID(); let envelope: PlanEnvelope }

func readPlanFile(_ url: URL) throws -> PlanEnvelope {
    let access = url.startAccessingSecurityScopedResource()
    defer { if access { url.stopAccessingSecurityScopedResource() } }
    let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
    guard size <= 2_000_000 else { throw PlanError.invalid("Choose a plan JSON file smaller than 2 MB.") }
    let data = try Data(contentsOf: url)
    if let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
       object["packageType"] as? String == "stride.coach-review" {
        throw PlanError.invalid("This is Olivia’s review, not a training plan. Open Today → Settings → From Olivia → Import Olivia’s review to import it.")
    }
    do {
        return try JSONCodec.decoder.decode(PlanEnvelope.self, from: data).validated()
    } catch DecodingError.keyNotFound(let key, _) {
        throw PlanError.invalid("The plan JSON is missing ‘\(key.stringValue)’. Ask Olivia for a Coach Oli plan JSON containing schemaVersion, goal and sessions. Coach reviews use Import Olivia’s review in From Olivia instead.")
    }
}

struct PlanView: View {
    @EnvironmentObject private var store: AppStore
    @Binding var showRun: Bool
    @State private var selectedDate = Date()
    @State private var editing: PlannedSession?
    private var scheduled: [PlannedSession] {
        RunPresentation.scheduled(sessions: store.data.sessions, history: store.data.history, reported: store.data.reportedHistory ?? [])
    }
    private func weekColor(_ date: Date) -> Color {
        if store.data.history.contains(where: { $0.finished && Calendar.current.isDate($0.startedAt, inSameDayAs: date) }) { return OliviaTheme.charcoal }
        if (store.data.reportedHistory ?? []).contains(where: { $0.status == .completed && Calendar.current.isDate($0.date, inSameDayAs: date) }) { return OliviaTheme.charcoal }
        if scheduled.contains(where: { Calendar.current.isDate($0.scheduledDate, inSameDayAs: date) }) { return OliviaTheme.olive }
        return OliviaTheme.ivory
    }
    private var week: [Date] {
        let start = TrainingCalendar.monday.dateInterval(of: .weekOfYear, for: selectedDate)?.start ?? selectedDate
        return (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: start) }
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ScheduledRunCalendar(selectedDate: $selectedDate, sessions: scheduled, history: store.data.history, reported: store.data.reportedHistory ?? [])
                    Text("THIS WEEK").font(.caption.bold())
                    HStack(spacing: 0) {
                        ForEach(week, id: \.self) { date in
                            Button { selectedDate = date } label: {
                                VStack(spacing: 7) {
                                    Circle().fill(weekColor(date)).frame(width: 10, height: 10).overlay(Circle().stroke(OliviaTheme.charcoal, lineWidth: 1))
                                    Text(date.formatted(.dateTime.weekday(.narrow))).font(.caption2.bold())
                                    Text(date.formatted(.dateTime.day())).font(.caption2)
                                }.frame(maxWidth: .infinity, minHeight: 52)
                            }.buttonStyle(.plain).accessibilityLabel(date.formatted(date: .complete, time: .omitted))
                        }
                    }.background(alignment: .top) { Rectangle().fill(OliviaTheme.olive).frame(height: 2).padding(.top, 10) }
                    Divider()
                    Text(selectedDate.formatted(date: .complete, time: .omitted)).font(.headline)
                    let sessions = scheduled.filter { Calendar.current.isDate($0.scheduledDate, inSameDayAs: selectedDate) }
                    if sessions.isEmpty {
                        let recorded = store.data.history.contains { Calendar.current.isDate($0.startedAt, inSameDayAs: selectedDate) }
                            || (store.data.reportedHistory ?? []).contains { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
                        Text(recorded ? "Run recorded. Your results are in Progress." : "Rest day. Room to recover.")
                    }
                    ForEach(sessions) { session in
                        NavigationLink { SessionDetail(session: session, showRun: $showRun) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(session.title).font(.headline)
                                    Text(session.scheduleLabel).font(.caption)
                                }
                                Spacer(); Image(systemName: "chevron.right")
                            }.foregroundStyle(OliviaTheme.charcoal).padding(.vertical, 10)
                        }.buttonStyle(.plain)
                    }
                    NavigationLink { AgentView() } label: { Label("Import a session", systemImage: "tray.and.arrow.down") }
                        .buttonStyle(.bordered).frame(minHeight: 44)
                }.padding(20)
            }.athleteTabContent().oliviaSurface().navigationTitle("Plan").navigationBarTitleDisplayMode(.inline)
                .sheet(item: $editing) { SessionEditor(original: $0) }
        }
    }
}

struct PlanReview: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let envelope: PlanEnvelope
    var body: some View {
        NavigationStack {
            List {
                StoreErrorNotice()
                Section {
                    Text("Review before importing").font(.title2.bold())
                    Text("Sessions with matching IDs will be updated. Other sessions and all run history stay in place. An active workout keeps its original instructions.")
                    if let goal = envelope.goal { Text("Goal: \(goal.title) · \(goal.targetDate.formatted(date: .abbreviated, time: .omitted))") }
                }
                ForEach(envelope.sessions) { session in
                    Section(session.title) {
                        Text("\(session.scheduleLabel) · \(session.environment.title)")
                        ForEach(session.blocks) { block in
                            VStack(alignment: .leading) {
                                Text("\(block.title) · \(block.targetDescription)")
                                if !block.instruction.isEmpty { Text(block.instruction).font(.caption).foregroundStyle(OliviaTheme.charcoal) }
                                if let audioID = block.audioID, store.audioURL(audioID) == nil {
                                    Label("Audio missing; assign it after import", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(OliviaTheme.olive)
                                }
                            }
                        }
                    }
                }
                Section {
                    Button("Import \(envelope.sessions.count) sessions") {
                        if store.merge(envelope) { store.notice = "Plan imported"; dismiss() }
                    }.buttonStyle(RunButtonStyle())
                }
            }.oliviaSurface().navigationTitle("Plan preview").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

struct SessionDetail: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var runner: SessionRunner
    @Environment(\.dismiss) private var dismiss
    let session: PlannedSession
    @Binding var showRun: Bool
    @State private var editing: PlannedSession?
    @State private var deleting = false
    var latest: PlannedSession { store.data.sessions.first { $0.id == session.id } ?? session }
    var body: some View {
        List {
            Section {
                SessionCard(session: latest).listRowInsets(EdgeInsets())
                RunStationLine(session: latest)
                NavigationLink { SessionAudioView(session: latest) } label: { Label("Guidance for this run", systemImage: "waveform") }
            }
            Section("Intervals") {
                ForEach(Array(latest.blocks.enumerated()), id: \.element.id) { index, block in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(index + 1). \(block.title)").font(.headline)
                        Text(block.targetDescription).foregroundStyle(OliviaTheme.olive)
                        if !block.instruction.isEmpty { Text(block.instruction).font(.subheadline) }
                        if let audioID = block.audioID {
                            Label(store.data.audio.first(where: { $0.id == audioID })?.name ?? "Missing audio — edit to assign", systemImage: "waveform")
                                .font(.caption).foregroundStyle(OliviaTheme.charcoal)
                        } else { Text("No audio assigned").font(.caption).foregroundStyle(OliviaTheme.charcoal) }
                    }.padding(.vertical, 5)
                }
            }
            Section {
                Text("Start your music when you’re ready.").font(.footnote).foregroundStyle(OliviaTheme.charcoal)
                Button("Start this run") { runner.start(latest, store: store); showRun = true }
                    .buttonStyle(RunButtonStyle()).disabled(runner.state != .idle)
                if runner.state != .idle { Text("Finish or discard your current run before starting another.").font(.caption) }
                Button("Edit session") { editing = latest }
                Button("Delete scheduled session", role: .destructive) { deleting = true }
            }
        }.oliviaSurface().navigationTitle("Session").navigationBarTitleDisplayMode(.inline)
            .sheet(item: $editing) { SessionEditor(original: $0) }
            .confirmationDialog("Delete this session? Saved runs will remain in history.", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete session", role: .destructive) {
                    if store.update({ $0.sessions.removeAll { $0.id == session.id } }) { dismiss() }
                }
            }
    }
}

struct SessionEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PlannedSession
    init(original: PlannedSession) { _draft = State(initialValue: original) }
    var body: some View {
        NavigationStack {
            Form {
                StoreErrorNotice()
                Section("Session") {
                    TextField("Name", text: $draft.title)
                    DatePicker("Scheduled day", selection: $draft.scheduledDate, displayedComponents: .date)
                    Toggle("Set planned start time", isOn: Binding(get: { draft.plannedStartTime != nil }, set: { draft.plannedStartTime = $0 ? "08:20" : nil }))
                    if draft.plannedStartTime != nil {
                        DatePicker("Start time", selection: Binding(get: { draft.intendedStartDate }, set: {
                            let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
                            draft.plannedStartTime = String(format: "%02d:%02d", parts.hour ?? 8, parts.minute ?? 20)
                        }), displayedComponents: .hourAndMinute)
                        Text("Local time on the scheduled day. This does not create a notification.").font(.caption).foregroundStyle(OliviaTheme.charcoal)
                    }
                    Picker("Environment", selection: $draft.environment) {
                        ForEach(RunEnvironment.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    TextField("Notes", text: $draft.notes, axis: .vertical)
                }
                Section("Intervals — tap to edit") {
                    ForEach($draft.blocks) { $block in
                        NavigationLink { BlockEditor(block: $block) } label: {
                            VStack(alignment: .leading) { Text(block.title); Text(block.targetDescription).font(.caption).foregroundStyle(OliviaTheme.charcoal) }
                        }
                    }.onDelete { draft.blocks.remove(atOffsets: $0) }.onMove { draft.blocks.move(fromOffsets: $0, toOffset: $1) }
                    Button("Add interval") { draft.blocks.append(TrainingBlock(title: "Run", durationSeconds: 300)) }
                    Text("Use Edit above to reorder or remove intervals. Repeat a run/recovery pair by adding more intervals.").font(.caption).foregroundStyle(OliviaTheme.charcoal)
                }
                Section {
                    Button("Save session") { if store.saveSession(draft) { store.notice = "Session saved"; dismiss() } }.buttonStyle(RunButtonStyle())
                }
            }.oliviaSurface().navigationTitle("Edit session").toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { EditButton() }
            }
        }
    }
}

struct BlockEditor: View {
    @EnvironmentObject private var store: AppStore
    @Binding var block: TrainingBlock
    var body: some View {
        Form {
            TextField("Interval name", text: $block.title)
            Picker("Activity for coaching totals", selection: $block.activity) {
                Text("Automatic from interval name").tag(Optional<BlockActivity>.none)
                ForEach(BlockActivity.allCases, id: \.self) { activity in
                    Text(activity.rawValue.capitalized).tag(Optional(activity))
                }
            }
            Toggle("Distance target", isOn: Binding(get: { block.distanceMeters != nil }, set: { distance in
                block.distanceMeters = distance ? 1000 : nil; block.durationSeconds = distance ? nil : 300
            }))
            if block.distanceMeters != nil {
                TextField("Meters", value: Binding(get: { block.distanceMeters ?? 1000 }, set: { block.distanceMeters = $0 }), format: .number).keyboardType(.decimalPad)
                Text("Treadmill distance is estimated from motion, or entered manually from the treadmill display.").font(.caption).foregroundStyle(OliviaTheme.charcoal)
            } else {
                TextField("Seconds", value: Binding(get: { block.durationSeconds ?? 300 }, set: { block.durationSeconds = $0 }), format: .number).keyboardType(.decimalPad)
                Text("Duration in seconds (for example, 300 = 5 minutes).").font(.caption).foregroundStyle(OliviaTheme.charcoal)
            }
            TextField("Coaching instruction", text: $block.instruction, axis: .vertical)
            Picker("Audio at interval start", selection: $block.audioID) {
                Text("None").tag(Optional<UUID>.none)
                ForEach(store.data.audio) { asset in Text(asset.name).tag(Optional(asset.id)) }
            }
            Text("The entire clip plays unless you pause or move to another interval. Spotify stays lowered while a guidance track is playing, including silence inside that track.").font(.caption).foregroundStyle(OliviaTheme.charcoal)
        }.oliviaSurface().navigationTitle("Interval")
    }
}

struct GoalEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var date = Date()
    @State private var km = 5.0
    var body: some View {
        NavigationStack {
            Form {
                StoreErrorNotice()
                TextField("Goal name", text: $title)
                DatePicker("Target date", selection: $date, displayedComponents: .date)
                TextField("Distance in km", value: $km, format: .number).keyboardType(.decimalPad)
                Text("Your training agent supplies the schedule; setting a goal does not generate a plan automatically.").font(.footnote).foregroundStyle(OliviaTheme.charcoal)
                Button("Save goal") {
                    let goal = TrainingGoal(title: title, targetDate: date, distanceKM: km)
                    do {
                        _ = try PlanEnvelope(schemaVersion: 1, goal: goal, sessions: []).validated()
                        if store.update({ $0.goal = goal }) { dismiss() }
                    } catch { store.error = error.localizedDescription }
                }.buttonStyle(RunButtonStyle())
            }.oliviaSurface().navigationTitle("Your goal").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
                .onAppear { if let goal = store.data.goal { title = goal.title; date = goal.targetDate; km = goal.distanceKM } }
        }
    }
}
