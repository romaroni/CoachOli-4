import SwiftUI

struct HealthRecoveryView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var runner: SessionRunner
    @StateObject private var importer = HealthHistoryImporter()
    @State private var since = Calendar.current.date(byAdding: .year, value: -3, to: Date()) ?? Date()
    @State private var coachOnly = true
    @State private var selected = Set<UUID>()
    @State private var problem: String?
    @State private var operation: Task<Void, Never>?
    private var rows: [HealthWorkoutRecord] { importer.preview.filter { !coachOnly || $0.recoveredCoachOli } }
    private func duplicate(_ record: HealthWorkoutRecord) -> Bool {
        HealthHistoryRules.alreadyImported(record, health: store.data.healthWorkouts ?? [], native: store.data.history)
    }
    private func overlap(_ record: HealthWorkoutRecord) -> Bool {
        HealthHistoryRules.possibleOverlap(record, native: store.data.history, reported: store.data.reportedHistory ?? [])
    }
    var body: some View {
        List {
            StoreErrorNotice()
            Section("Recover runs and explore your history") {
                Text("Recover Coach Oli workouts saved in Health, or review older running and walking workouts from other sources.")
                Text("Only workouts, distance and heart rate are requested. Plans, audio, reflections, effort and interval completion cannot be restored from Health.").font(.footnote)
                DatePicker("Workouts since", selection: $since, in: ...Date(), displayedComponents: .date)
                Button("Review Apple Health workouts") {
                    problem = nil; selected = []
                    operation = Task {
                        do { try await importer.load(since: since) }
                        catch is CancellationError {} catch { problem = error.localizedDescription }
                    }
                }.disabled(importer.working || runner.state != .idle)
                if !importer.status.isEmpty { Text(importer.status).font(.footnote) }
                if let problem { Text(problem).foregroundStyle(OliviaTheme.danger) }
                if importer.working {
                    ProgressView()
                    Button("Cancel", role: .cancel) { operation?.cancel() }
                }
            }
            if !importer.preview.isEmpty {
                Section {
                    Toggle("Coach Oli / Stride sources only", isOn: $coachOnly)
                    Text(coachOnly ? "Matches the app’s bundle identifier or sources named Coach Oli or Stride. Turn this off to review other running and walking history." : "Other-source workouts stay labeled Apple Health history, separate from coached sessions.").font(.footnote)
                    Button("Select eligible workouts") {
                        selected.formUnion(rows.filter { !duplicate($0) && !overlap($0) }.map(\.id))
                    }.disabled(importer.working)
                    Button("Clear selection") { selected = [] }.disabled(importer.working)
                    Text("Possible overlaps are not selected automatically. Review their dates before selecting them.").font(.footnote)
                }
                Section("\(rows.count) workouts · \(selected.count) selected") {
                    ForEach(rows) { record in
                        Toggle(isOn: Binding(get: { selected.contains(record.id) }, set: { enabled in
                            if enabled { selected.insert(record.id) } else { selected.remove(record.id) }
                        })) {
                            VStack(alignment: .leading, spacing: 4) {
                                HealthWorkoutRow(record: record)
                                if duplicate(record) { Text("Already in Coach Oli").font(.caption.bold()) }
                                else if overlap(record) { Text("Possible overlap with an existing run — review before importing").font(.caption).foregroundStyle(OliviaTheme.peach) }
                            }
                        }.disabled(duplicate(record) || importer.working)
                    }
                }
                Section {
                    Button("Import \(selected.count) selected workouts") {
                        let records = importer.preview.filter { selected.contains($0.id) && !duplicate($0) }
                        problem = nil
                        operation = Task {
                            do {
                                let ready = try await importer.prepareImport(records)
                                try Task.checkCancellation()
                                guard runner.state == .idle else { problem = "Finish your current run before importing."; return }
                                if store.importHealthHistory(ready) { selected = [] }
                            } catch is CancellationError {} catch { problem = error.localizedDescription }
                        }
                    }.buttonStyle(RunButtonStyle()).disabled(selected.isEmpty || importer.working || runner.state != .idle)
                    Text("Imports a local copy only. Nothing is written to or deleted from Apple Health.").font(.footnote)
                }
            }
            Section {
                NavigationLink { HealthHistoryView() } label: { Label("History and insights", systemImage: "chart.bar") }
                Text("For Olivia to analyze this history, prepare a new request in From Olivia after importing. Nothing is sent automatically.").font(.footnote)
                if !store.notice.isEmpty { Text(store.notice).font(.footnote) }
            }
        }.oliviaSurface().navigationTitle("Import from Apple Health").navigationBarTitleDisplayMode(.inline)
            .onChange(of: coachOnly) { _, _ in selected = [] }
            .onDisappear { operation?.cancel() }
    }
}
struct HealthWorkoutRow: View {
    let record: HealthWorkoutRecord
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(record.activity.title) · \(record.startedAt.formatted(date: .abbreviated, time: .shortened))").font(.headline)
            Text("\(clockText(record.durationSeconds)) · \(record.distanceMeters.map { String(format: "%.2f km", $0 / 1000) } ?? "Distance unavailable")").font(.subheadline)
            Text("\(record.sourceName) · \(record.recoveredCoachOli ? "Coach Oli source · Apple Health" : "Apple Health history")").font(.caption)
            if record.userEntered == true { Text("Marked manually entered in Apple Health").font(.caption) }
        }
    }
}
struct HealthWorkoutDetail: View {
    @EnvironmentObject private var store: AppStore
    let record: HealthWorkoutRecord
    @State private var confirmingRemove = false
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        List {
            Section { HealthWorkoutRow(record: record) }
            Section("Available measurements") {
                LabeledContent("Recorded time", value: clockText(record.durationSeconds))
                LabeledContent("Distance", value: record.distanceMeters.map { String(format: "%.2f km", $0 / 1000) } ?? "Unavailable")
                LabeledContent("Average heart rate", value: record.heartRateAverageBPM.map { String(format: "%.0f bpm", $0) } ?? "Unavailable")
                LabeledContent("Max heart rate", value: record.heartRateMaxBPM.map { String(format: "%.0f bpm", $0) } ?? "Unavailable")
                if let note = record.heartRateNote { Text(note).font(.footnote) }
            }
            Section("Source and recovery") {
                Text(record.sourceName)
                Text(record.sourceBundleIdentifier).font(.caption)
                Text(record.userEntered.map { $0 ? "Health marks this workout as manually entered." : "Health does not mark this workout as manually entered." } ?? "Health did not supply a manual-entry flag.").font(.footnote)
                Text("Recovered from Apple Health. Planned intervals, effort, reflections, guidance and completion against a plan are unknown. This does not recreate the original coached session.").font(.footnote)
                Button("Remove local copy", role: .destructive) { confirmingRemove = true }
            }
        }.oliviaSurface().navigationTitle("Health workout").navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Remove this imported copy? The original workout stays in Apple Health.", isPresented: $confirmingRemove, titleVisibility: .visible) {
                Button("Remove local copy", role: .destructive) {
                    if store.update({ $0.healthWorkouts?.removeAll { $0.id == record.id } }) { dismiss() }
                }
            }
    }
}
struct HealthHistoryView: View {
    @EnvironmentObject private var store: AppStore
    @State private var activity = HealthActivity.running
    private var records: [HealthWorkoutRecord] { (store.data.healthWorkouts ?? []).filter { $0.activity == activity }.sorted { $0.startedAt > $1.startedAt } }
    private var observations: [HistoryObservation] { HealthHistoryInsights.observations(health: store.data.healthWorkouts ?? [], native: store.data.history, activity: activity) }
    private var months: [HistoryMonth] { HealthHistoryInsights.months(observations) }
    var body: some View {
        List {
            Section {
                Picker("Activity", selection: $activity) { ForEach(HealthActivity.allCases) { Text($0.title + "s").tag($0) } }.pickerStyle(.segmented)
                NavigationLink { HealthRecoveryView() } label: { Label("Review more Health workouts", systemImage: "heart.text.square") }
                Text("Insights use imported workouts and app-recorded runs. Running and walking stay separate. Manually reported runs are separate; Health manual-entry flags and sources are retained.").font(.footnote)
            }
            Section("Your recorded history") {
                LabeledContent("Workouts", value: String(observations.count))
                LabeledContent("Known distance", value: String(format: "%.1f km", observations.compactMap(\.distance).reduce(0,+) / 1000))
                LabeledContent("Recorded time", value: String(format: "%.1f h", observations.reduce(0) { $0 + $1.seconds } / 3600))
                LabeledContent("Workouts with heart rate", value: String(observations.filter(\.hasHeartRate).count))
                if let first = observations.map(\.date).min(), let last = observations.map(\.date).max() {
                    Text("\(first.formatted(date: .abbreviated, time: .omitted)) – \(last.formatted(date: .abbreviated, time: .omitted))").font(.footnote)
                }
                if observations.contains(where: { $0.distance == nil }) { Text("Unknown distances are excluded from distance totals, while their workouts and recorded time still count.").font(.footnote) }
            }
            Section("Last 28 days and previous 28") {
                Text(recentComparison).font(.subheadline)
                Text("Workout totals describe volume and frequency. They do not establish running-only pace, fitness changes or recovery needs.").font(.footnote)
            }
            Section("By month") {
                Text("Only available imported data is shown; an absent month does not prove there was no activity.").font(.footnote)
                if months.isEmpty { Text("Import workouts to see your history.") }
                ForEach(months) { month in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(month.start.formatted(.dateTime.month(.wide).year())).font(.headline)
                        Text("\(month.count) workouts · \(String(format: "%.1f km", month.meters / 1000)) · \(clockText(month.seconds))").font(.subheadline)
                        if month.unknownDistanceCount > 0 { Text("\(month.unknownDistanceCount) without distance").font(.caption) }
                    }
                }
            }
            Section("Imported workouts") {
                ForEach(records) { record in NavigationLink { HealthWorkoutDetail(record: record) } label: { HealthWorkoutRow(record: record) } }
            }
        }.oliviaSurface().navigationTitle("History and insights").navigationBarTitleDisplayMode(.inline)
    }
    private var recentComparison: String {
        let now = Date(), calendar = Calendar.current
        let recent = calendar.date(byAdding: .day, value: -28, to: now) ?? now
        let earlier = calendar.date(byAdding: .day, value: -56, to: now) ?? recent
        let current = observations.filter { $0.date >= recent && $0.date <= now }
        let previous = observations.filter { $0.date >= earlier && $0.date < recent }
        return "Last 28 days: \(current.count) workouts, \(String(format: "%.1f km", current.compactMap(\.distance).reduce(0,+) / 1000)). Previous 28 days: \(previous.count) workouts, \(String(format: "%.1f km", previous.compactMap(\.distance).reduce(0,+) / 1000))."
    }
}
