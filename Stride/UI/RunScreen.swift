import SwiftUI

struct RunScreen: View {
    @EnvironmentObject private var runner: SessionRunner
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var audio: AudioService
    @Binding var showRun: Bool
    @State private var confirmingEnd = false
    @State private var confirmingDiscard = false
    @State private var showMap = false
    @State private var showCue = false
    @State private var distanceEditor = false
    @State private var manualKM = ""
    @State private var effort = 5
    @State private var notes = ""
    @State private var saveHealth = false
    private var runningOrPaused: Bool { runner.state == .running || runner.state == .paused }
    var body: some View {
        NavigationStack {
            Group {
                if runner.state == .summary || runner.state == .finishing { completion }
                else { activeViewport }
            }
            .oliviaSurface().navigationTitle("").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Back") { showRun = false } }
                ToolbarItem(placement: .principal) { Text("COACH OLI").font(.caption.bold()).tracking(1) }
            }
            .interactiveDismissDisabled(runner.active)
            .onChange(of: runner.state) { _, state in if state == .idle { showRun = false } }
            .alert("Workout message", isPresented: Binding(get: { runner.error != nil }, set: { if !$0 { runner.error = nil } })) {
                Button("OK", role: .cancel) { runner.error = nil }
            } message: { Text(runner.error ?? "") }
            .confirmationDialog("End this run and review your summary?", isPresented: $confirmingEnd, titleVisibility: .visible) {
                Button("End run", role: .destructive) { runner.end() }
            }
            .confirmationDialog("Discard this run? It will not be added to history.", isPresented: $confirmingDiscard, titleVisibility: .visible) {
                Button("Discard run", role: .destructive) { Task { await runner.discard() } }
            }
            .alert("Treadmill total distance", isPresented: $distanceEditor) {
                TextField("Total kilometres", text: $manualKM).keyboardType(.decimalPad)
                Button("Apply") {
                    if let km = Double(manualKM.replacingOccurrences(of: ",", with: ".")) { runner.setTreadmillDistance(km: km) }
                    else { runner.error = "Enter a valid distance in kilometres." }
                }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Enter total distance for the whole run.") }
            .sheet(isPresented: $showMap) {
                NavigationStack { LiveRunMapScreen().toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { showMap = false } } } }
            }
            .sheet(isPresented: $showCue) {
                NavigationStack {
                    ScrollView { Text(runner.message).font(.title2).padding(24) }
                        .oliviaSurface().navigationTitle("Olivia’s cue")
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { showCue = false } } }
                }.presentationDetents([.medium, .large])
            }
        }.preferredColorScheme(.dark)
    }
    // Only the completion/details sheets scroll. The active workout always fits its height proposal.
    private var activeViewport: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 620
            ZStack {
                VStack(spacing: compact ? 6 : 10) {
                    sessionProgress
                    stationSign(compact: compact)
                    Text(primaryMetric).font(.system(size: compact ? 68 : 92, weight: .semibold).monospacedDigit())
                        .minimumScaleFactor(0.45).lineLimit(1).frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityLabel(runner.currentBlock?.durationSeconds != nil ? "Interval remaining " + primaryMetric : "Interval distance " + primaryMetric)
                        .layoutPriority(1)
                    Text(nextLine).font(.system(size: compact ? 12 : 15, weight: .medium))
                        .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
                    cueLine(compact: compact)
                    HStack {
                        metric(clockText(runner.elapsed), title: "ACTIVE TIME")
                        Spacer()
                        metric(String(format: "%.2f km", runner.distance / 1000), title: "DISTANCE")
                    }.frame(height: compact ? 36 : 44)
                }.padding(compact ? 12 : 18)
                if let moment = runner.moment, moment.expiresAt > Date() {
                    RunMomentOverlay(moment: moment, dismiss: runner.dismissMoment)
                        .transition(.opacity).zIndex(1)
                }
            }
            // Controls sit outside/above the Moment overlay and remain reachable.
            .safeAreaInset(edge: .bottom, spacing: 0) { runControls }
        }.background(OliviaTheme.ivory)
    }
    private var sessionProgress: some View {
        VStack(spacing: 4) {
            HStack {
                Text(runner.state == .preparing ? "PREPARING" : runner.state == .paused ? "PAUSED" : "SESSION PROGRESS")
                Spacer()
                Text("\(Int((runner.sessionProgress * 100).rounded(.down)))%").monospacedDigit()
            }.font(.system(size: 11, weight: .bold))
            ProgressView(value: runner.sessionProgress).tint(OliviaTheme.olive)
        }.frame(height: 26)
    }
    private func stationSign(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Circle().fill(OliviaTheme.olive).frame(width: 8, height: 8)
                Text(activityTitle).font(.system(size: 10, weight: .bold)).tracking(1)
                Spacer()
                Text("\(min(runner.blockIndex + 1, runner.session?.blocks.count ?? 0))/\(runner.session?.blocks.count ?? 0)").font(.system(size: 11, weight: .bold).monospacedDigit())
            }
            Text(runner.currentBlock?.title ?? "Getting ready").font(.system(size: compact ? 19 : 24, weight: .bold))
                .lineLimit(1).minimumScaleFactor(0.65)
        }.padding(10).frame(maxWidth: .infinity, minHeight: compact ? 58 : 68, alignment: .leading)
            .background(.black, in: RoundedRectangle(cornerRadius: 4)).foregroundStyle(.white)
    }
    private func cueLine(compact: Bool) -> some View {
        HStack(spacing: 9) {
            Button { runner.replayGuidance() } label: { CoachAvatar(size: compact ? 30 : 36) }
                .buttonStyle(.plain).disabled(runner.state != .running || runner.currentBlock?.audioID == nil)
                .accessibilityLabel("Replay Olivia’s cue")
            Button { showCue = true } label: {
                Text(runner.message).font(.system(size: compact ? 14 : 17)).multilineTextAlignment(.leading)
                    .lineLimit(2).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
            }.buttonStyle(.plain).accessibilityLabel("Read full cue. " + runner.message)
        }.frame(height: compact ? 44 : 60)
    }
    private func metric(_ value: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 20, weight: .semibold).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.system(size: 9, weight: .bold)).foregroundStyle(OliviaTheme.peach)
        }
    }
    private var runControls: some View {
        VStack(spacing: 6) {
            Button {
                if runner.state == .paused { runner.resume() } else { runner.pause() }
            } label: { Label(runner.state == .paused ? "Resume run" : runner.state == .preparing ? "Preparing…" : "Pause run", systemImage: runner.state == .paused ? "play.fill" : "pause.fill") }
                .buttonStyle(RunButtonStyle()).disabled(!runningOrPaused)
            HStack(spacing: 4) {
                compactAction("Replay", icon: "speaker.wave.2") { runner.replayGuidance() }
                    .disabled(runner.state != .running || runner.currentBlock?.audioID == nil)
                compactAction("Next", icon: "forward.end") { runner.skip() }.disabled(runner.state != .running)
                if runner.session?.environment == .outdoor {
                    compactAction("Route", icon: "map") { showMap = true }
                } else {
                    compactAction("Distance", icon: "ruler") { manualKM = String(format: "%.2f", runner.distance / 1000); distanceEditor = true }.disabled(!runningOrPaused)
                }
                Divider().frame(height: 30)
                compactAction("End", icon: "stop.circle") { confirmingEnd = true }.foregroundStyle(OliviaTheme.danger).disabled(!runningOrPaused)
            }
        }.padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 8).background(OliviaTheme.ivory)
    }
    private func compactAction(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) { Image(systemName: icon).font(.system(size: 16)); Text(title).font(.system(size: 10, weight: .medium)) }
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title)
    }
    private var activityTitle: String {
        if runner.state == .preparing { return "PREPARING" }
        if runner.state == .paused { return "PAUSED" }
        switch runner.currentBlock?.resolvedActivity {
        case .some(.run): return "RUN NOW"
        case .some(.walk): return "WALK NOW"
        case .some(.warmup): return "WARM UP"
        case .some(.cooldown): return "COOL DOWN"
        default: return "NEXT STATION"
        }
    }
    private var nextLine: String {
        guard let session = runner.session, session.blocks.indices.contains(runner.blockIndex + 1) else { return "Final station" }
        let remaining: String
        if let duration = runner.currentBlock?.durationSeconds { remaining = clockText(ceil(max(0, duration - runner.blockElapsed))) }
        else { remaining = String(format: "%.0f m", max(0, (runner.currentBlock?.distanceMeters ?? 0) - runner.blockDistance)) }
        return "Next: \(session.blocks[runner.blockIndex + 1].title) · in \(remaining)"
    }
    private var primaryMetric: String {
        if let duration = runner.currentBlock?.durationSeconds { return clockText(ceil(max(0, duration - runner.blockElapsed))) }
        return String(format: "%.0f m", runner.blockDistance)
    }
    private var recap: CoachMessage? {
        guard let id = runner.summary?.id else { return nil }
        return (store.data.coachMessages ?? []).filter { $0.kind == .recap && $0.runID == id && $0.isAvailable(at: Date()) }.max { $0.createdAt < $1.createdAt }
    }
    private var longestPriorDistance: Double {
        let native = store.data.history.filter { $0.finished && $0.id != runner.summary?.id }.map(\.distanceMeters)
        let imported = (store.data.healthWorkouts ?? []).filter { $0.activity == .running }.compactMap(\.distanceMeters)
        return (native + imported).max() ?? 0
    }
    private var completion: some View {
        ZStack {
            OliviaTheme.ivory.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    CoachFinishArtwork()
                    HStack { CoachAvatar(); Text("OLIVIA").font(.caption.bold()).tracking(1) }
                    if let record = runner.summary { Text(CoachCopyRotation.headline(record)).font(.largeTitle.bold()) }
                    if let record = runner.summary {
                        Text("\(String(format: "%.2f km", record.distanceMeters / 1000)) · \(clockText(record.elapsedSeconds))").font(.title.bold().monospacedDigit())
                        Text(record.resolvedHeartRateStatus.explanation).font(.footnote)
                        if let average = record.heartRateAverageBPM, let maximum = record.heartRateMaxBPM {
                            Text("Heart rate: \(Int(average.rounded())) avg · \(Int(maximum.rounded())) max bpm").font(.subheadline)
                        }
                        if let samples = record.heartRateSamples { Text("\(samples.count) active-window HR measurements received").font(.caption) }
                        Text("\(record.completedBlocks) of \(record.plannedBlocks) intervals completed · \(record.skippedBlocks) skipped")
                        if record.finished, record.distanceMeters > longestPriorDistance {
                            Text("Your longest recorded completed run.").font(.headline)
                        }
                    }
                    if let recap {
                        Text(recap.text)
                        if let id = recap.audioID, let url = store.audioURL(id) {
                            Button(audio.isPlaying ? "Stop recap" : "Play Olivia’s recap") {
                                if audio.isPlaying { audio.stop() } else { audio.play(url, purpose: .note) }
                            }.buttonStyle(.bordered)
                        }
                    }
                    if runner.canConfirmCooldownCompletion {
                        Button("Mark run complete") { runner.confirmCooldownCompletion() }.buttonStyle(.bordered)
                    }
                    Stepper("Effort: \(effort)/10", value: $effort, in: 1...10)
                    TextField("How did that feel?", text: $notes, axis: .vertical).textFieldStyle(.roundedBorder)
                    Toggle("Also save workout to Apple Health", isOn: $saveHealth)
                    if runner.state == .finishing { ProgressView("Saving your run…") }
                    Button("Save run") { Task { await runner.saveSummary(store: store, effort: effort, notes: notes, saveHealth: saveHealth) } }
                        .buttonStyle(RunButtonStyle()).disabled(runner.state == .finishing)
                    Button("Discard run", role: .destructive) { confirmingDiscard = true }.disabled(runner.state == .finishing)
                }.padding(24).background(.black.opacity(0.38), in: RoundedRectangle(cornerRadius: 8)).padding(12).foregroundStyle(.white)
            }
        }
        .onAppear {
            notes = runner.summary?.notes ?? ""; effort = runner.summary?.effort ?? 5
            if let recap, let id = recap.audioID, let url = store.audioURL(id) { audio.play(url, purpose: .note) }
        }
        .onDisappear { if !runner.active { audio.stop() } }
    }
}
