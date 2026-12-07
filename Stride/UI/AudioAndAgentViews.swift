import SwiftUI
import UniformTypeIdentifiers

struct AudioLibraryView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var runner: SessionRunner
    @EnvironmentObject private var audio: AudioService
    @AppStorage("duckMusic") private var duckMusic = true
    @State private var importing = false
    @State private var removing: AudioAsset?
    @State private var indexURL: URL?
    var body: some View {
            List {
                Section {
                    Text("Guidance audio").font(.title.bold())
                    Text("Import a clip to assign it to a session.").foregroundStyle(OliviaTheme.charcoal)
                    Button { importing = true } label: { Label("Import guidance audio", systemImage: "plus.circle.fill") }
                        .buttonStyle(RunButtonStyle()).disabled(runner.state != .idle)

                }
                if store.data.audio.isEmpty {
                    Section("Library") { Text("Your imported clips will appear here.").foregroundStyle(OliviaTheme.charcoal) }
                }
                if !store.data.audio.isEmpty && unassignedClips.isEmpty {
                    Section { Text("All clips are assigned to sessions. Open a run to hear its guidance.") }
                }
                if !unassignedClips.isEmpty {
                    Section("Unassigned audio") {
                        ForEach(unassignedClips) { asset in audioRow(asset) }
                    }
                }
                Section {
                    if audio.isPlaying { Button("Stop preview", role: .destructive) { audio.stop() }.disabled(runner.state != .idle) }
                    if !audio.message.isEmpty { Text(audio.message).font(.caption) }
                    if !store.notice.isEmpty { Label(store.notice, systemImage: "checkmark.circle").font(.caption) }
                }
                Section("Audio IDs for your agent") {
                    Text("Export the index so your agent can refer to imported clips by ID. The index contains names and durations, not audio bytes.").font(.footnote)
                    Button("Prepare audio index") { indexURL = store.exportAudioIndex() }
                    if let indexURL { ShareLink("Share audio index JSON", item: indexURL) }
                }
            }.oliviaSurface().navigationTitle("Audio files")
                .fileImporter(isPresented: $importing, allowedContentTypes: [.audio]) { result in
                    do { store.importAudio(try result.get()) } catch { store.error = error.localizedDescription }
                }
                .confirmationDialog("Remove this audio and clear its assignments from scheduled sessions?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
                    Button("Remove audio", role: .destructive) { if let asset = removing { store.removeAudio(asset) }; removing = nil }
                }
                .onAppear { audio.duckMusic = duckMusic }
    }
    private var unassignedClips: [AudioAsset] {
        let assigned = Set(store.data.sessions.flatMap { $0.blocks.compactMap(\.audioID) } + store.data.sessions.compactMap(\.briefingAudioID) + (store.data.coachMessages ?? []).compactMap(\.audioID))
        return store.data.audio.filter { !assigned.contains($0.id) }
    }

    private func audioRow(_ asset: AudioAsset) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(asset.name).font(.headline)
            Text(clockText(asset.duration)).font(.caption).foregroundStyle(OliviaTheme.charcoal)
            HStack {
                Button("Preview", systemImage: "play.fill") { if let url = store.audioURL(asset.id) { audio.play(url) } }
                    .buttonStyle(.bordered).disabled(runner.state != .idle)
                Spacer()
                Button("Remove", role: .destructive) { removing = asset }.disabled(runner.state != .idle)
            }
        }.padding(.vertical, 6)
    }

}

struct AgentView: View {
    @EnvironmentObject private var watchLink: PhoneWatchLink
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var runner: SessionRunner
    @State private var importing = false
    private enum ImportKind { case session, plan, review, message }
    @State private var importKind: ImportKind = .session
    @State private var planDraft: PlanDraft?
    @State private var reviewDraft: CoachReviewDraft?
    @State private var requestURL: URL?
    @State private var loading = false
    @State private var status = ""
    @State private var package: SessionPackageDraft?
    @State private var coachMessage: CoachMessageDraft?
    @State private var exportURL: URL?
    var body: some View {
            Form {
                StoreErrorNotice()
                Section("Bring in your training") {
                    Button { importKind = .session; importing = true } label: { Label("Import session ZIP", systemImage: "shippingbox") }
                        .buttonStyle(RunButtonStyle()).disabled(loading || runner.active)
                    Button("Import a coach message ZIP") { importKind = .message; importing = true }.disabled(loading || runner.active)
                    Button("Import plan from Olivia") { importKind = .plan; importing = true }.disabled(loading || runner.active)
                    Button("Import Olivia’s review") { importKind = .review; importing = true }.disabled(loading || runner.active)
                    if loading { SwiftUI.ProgressView("Checking your session…") }
                    if !status.isEmpty { Text(status).font(.footnote) }
                    if !store.notice.isEmpty { Label(store.notice, systemImage: "checkmark.circle").font(.footnote) }
                }
                Section("Send your progress") {
                    Button("Prepare request for Olivia") { requestURL = store.exportCoachRequest() }
                    if let requestURL { ShareLink("Share with Olivia", item: requestURL) }
                    Button("Prepare run history") { exportURL = store.exportHistory() }
                    Button("Prepare current plan") { exportURL = store.exportPlan() }
                    if let exportURL { ShareLink("Share prepared file", item: exportURL) }
                    Text("You choose what to share. Nothing is sent automatically.").font(.footnote)
                }
                if !(store.data.coachMessages ?? []).isEmpty {
                    Section("Manage coach messages") {
                        ForEach(store.data.coachMessages ?? []) { message in
                            HStack { Text(message.title); Spacer(); Button("Delete", role: .destructive) {
                                _ = store.update { $0.coachMessages?.removeAll { $0.id == message.id } }
                            }.buttonStyle(.borderless) }
                        }
                    }
                }
                if let review = store.data.coachReview {
                    Section { NavigationLink("Review details and app feedback") { SavedCoachReviewView(review: review) } }
                }
            }.oliviaSurface().navigationTitle("From Olivia").navigationBarTitleDisplayMode(.inline)
                .sheet(item: $coachMessage) { CoachMessagePreview(draft: $0) }
                .sheet(item: $package) { SessionPackageReview(draft: $0) }
                .sheet(item: $planDraft) { PlanReview(envelope: $0.envelope) }
                .sheet(item: $reviewDraft) { CoachReviewPreview(review: $0.review) }
                .fileImporter(isPresented: $importing, allowedContentTypes: (importKind == .session || importKind == .message) ? [.zip] : [.json]) { result in
                    switch result {
                    case .failure(let error):
                        if (error as NSError).code != NSUserCancelledError { store.error = error.localizedDescription }
                    case .success(let url):
                        switch importKind {
                        case .plan:
                            do { planDraft = PlanDraft(envelope: try readPlanFile(url)) }
                            catch { store.error = error.localizedDescription }
                        case .review:
                            do { reviewDraft = CoachReviewDraft(review: try readCoachReview(url)) }
                            catch { store.error = error.localizedDescription }
                        case .message:
                            loading = true; status = "Checking Olivia’s message…"
                            Task {
                                defer { loading = false }
                                do { coachMessage = try await Task.detached(priority: .userInitiated) { try CoachMessageDraft.load(from: url) }.value; status = "Message ready to review." }
                                catch { store.error = error.localizedDescription; status = "Couldn’t import this message." }
                            }
                        case .session:
                            loading = true; status = "Validating ZIP…"
                            Task {
                                defer { loading = false }
                                do {
                                    let loaded = try await Task.detached(priority: .userInitiated) { try SessionPackageDraft.load(from: url) }.value
                                    package = loaded; status = "Package validated. Review it before importing."
                                } catch { status = "Couldn’t import this package"; store.error = error.localizedDescription }
                            }
                        }
                    }
                }
    }
}

struct SessionPackageReview: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let draft: SessionPackageDraft
    var body: some View {
        NavigationStack {
            List {
                StoreErrorNotice()
                Section {
                    SessionCard(session: draft.manifest.session).listRowInsets(EdgeInsets())
                    if store.data.sessions.contains(where: { $0.id == draft.manifest.session.id }) {
                        Label("Replaces the scheduled session with this ID. Saved history remains.", systemImage: "arrow.triangle.2.circlepath").font(.footnote).foregroundStyle(OliviaTheme.olive)
                    }
                    Text("\(draft.audio.count) playable audio files checked. Nothing is added until you tap Import.").font(.footnote)
                }
                Section("Intervals") {
                    ForEach(draft.manifest.session.blocks) { block in
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(block.title) · \(block.targetDescription)").font(.headline)
                            if !block.instruction.isEmpty { Text(block.instruction).font(.subheadline) }
                            if let audio = draft.audio.first(where: { $0.id == block.audioID }) {
                                Label("\(audio.name) · \(clockText(audio.duration))", systemImage: "waveform").font(.caption).foregroundStyle(OliviaTheme.olive)
                            } else { Text("No audio for this interval").font(.caption).foregroundStyle(OliviaTheme.charcoal) }
                        }.padding(.vertical, 5)
                    }
                }
                Section {
                    Button("Import session and audio") { if store.importPackage(draft) { dismiss() } }.buttonStyle(RunButtonStyle())
                }
            }.oliviaSurface().navigationTitle("Session preview").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}
