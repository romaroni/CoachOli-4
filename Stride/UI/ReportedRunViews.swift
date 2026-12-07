import SwiftUI

struct ReportedRunEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedSession: UUID?
    @State private var title = ""
    @State private var date = Date()
    @State private var status = ReportedRunStatus.completed
    @State private var minutes = ""
    @State private var kilometers = ""
    @State private var notes = ""
    private var availableSessions: [PlannedSession] {
        RunPresentation.scheduled(sessions: store.data.sessions, history: store.data.history, reported: store.data.reportedHistory ?? [])
            .filter { $0.scheduledDate <= Date() }.sorted { $0.scheduledDate < $1.scheduledDate }
    }
    var body: some View {
        NavigationStack {
            Form {
                StoreErrorNotice()
                Section {
                    Text("Log a run completed before Coach Oli could record it. This entry is labeled manually reported. Leave unknown measurements blank.")
                    Picker("Session", selection: $selectedSession) {
                        Text("Other run").tag(Optional<UUID>.none)
                        ForEach(availableSessions) { session in Text(session.title).tag(Optional(session.id)) }
                    }.onChange(of: selectedSession) { _, id in
                        if let session = availableSessions.first(where: { $0.id == id }) { title = session.title; date = session.scheduledDate }
                    }
                    TextField("Run name", text: $title)
                    DatePicker("Run date", selection: $date, in: ...Date(), displayedComponents: .date)
                    Picker("Result", selection: $status) {
                        Text("Completed").tag(ReportedRunStatus.completed)
                        Text("Ended early").tag(ReportedRunStatus.endedEarly)
                    }
                }
                Section("Optional measurements") {
                    TextField("Active minutes — if known", text: $minutes).keyboardType(.decimalPad)
                    TextField("Kilometres — if known", text: $kilometers).keyboardType(.decimalPad)
                    TextField("Your notes", text: $notes, axis: .vertical)
                }
                Button("Save earlier run") { save() }.buttonStyle(RunButtonStyle())
            }.oliviaSurface().navigationTitle("Add earlier run").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
    private func save() {
        do {
            func value(_ text: String) throws -> Double? {
                let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if clean.isEmpty { return nil }
                guard let number = Double(clean.replacingOccurrences(of: ",", with: ".")), number.isFinite else { throw PlanError.invalid("Use a number for known measurements, or leave them blank.") }
                return number
            }
            let record = try ReportedRun(sessionID: selectedSession, title: title, date: date, status: status,
                elapsedSeconds: value(minutes).map { $0 * 60 }, distanceMeters: value(kilometers).map { $0 * 1000 }, effort: nil, notes: notes).validated()
            guard store.update({ data in
                if let id = record.sessionID,
                   data.history.contains(where: { $0.sessionID == id }) || (data.reportedHistory ?? []).contains(where: { $0.sessionID == id }) {
                    throw PlanError.invalid("That session is already in history.")
                }
                data.reportedHistory = (data.reportedHistory ?? []) + [record]
            }) else { return }
            dismiss()
        } catch { store.error = error.localizedDescription }
    }
}
struct ReportedRunDetail: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let record: ReportedRun
    @State private var deleting = false
    var body: some View {
        Form {
            Section("Manually reported") {
                Text(record.title).font(.title2.bold())
                Text(record.date.formatted(date: .complete, time: .omitted))
                LabeledContent("Result", value: record.status == .completed ? "Completed" : "Ended early")
                LabeledContent("Active time", value: record.elapsedSeconds.map(clockText) ?? "Not recorded")
                LabeledContent("Distance", value: record.distanceMeters.map { String(format: "%.2f km", $0 / 1000) } ?? "Not recorded")
                Text("No app-recorded intervals, GPS route or sensor measurements are available for this entry.").font(.footnote)
                if !record.notes.isEmpty { Text(record.notes) }
            }
            Button("Delete manual entry", role: .destructive) { deleting = true }
        }.oliviaSurface().navigationTitle("Earlier run").navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Delete this manual entry?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete entry", role: .destructive) {
                    if store.update({ $0.reportedHistory?.removeAll { $0.id == record.id } }) { dismiss() }
                }
            }
    }
}
