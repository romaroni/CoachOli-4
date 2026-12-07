import SwiftUI

@main
@MainActor
struct StrideWatchApp: App {
    @WKApplicationDelegateAdaptor(StrideWatchDelegate.self) private var appDelegate
    @StateObject private var link: WatchLinkClient
    init() {
        let link = WatchLinkClient.shared
        _link = StateObject(wrappedValue: link)
    }
    var body: some Scene {
        WindowGroup { WatchRunView().environmentObject(link).preferredColorScheme(.dark) }
    }
}

private enum WatchPalette {
    static let ivory = Color.white
    static let olive = Color(red: 0.82, green: 0.08, blue: 0.07)
    static let peach = Color.white
    static let danger = Color(red: 151 / 255, green: 58 / 255, blue: 45 / 255)
}

private struct WatchControlStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(enabled ? .white : .gray)
            .background((configuration.role == .destructive ? WatchPalette.danger : WatchPalette.olive)
                .opacity(enabled ? (configuration.isPressed ? 0.6 : 1) : 0.3), in: RoundedRectangle(cornerRadius: 3))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

struct WatchRunView: View {
    @EnvironmentObject private var link: WatchLinkClient
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingControls = false
    @State private var endConfirmation = false
    @State private var skipConfirmation = false
    @State private var confirmedRunID: UUID?
    @State private var confirmedBlockID: UUID?
    @State private var effort = 5
    @State private var notes = ""
    @State private var saveHealth = false

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                if let snapshot = link.snapshot, snapshot.phase == .running || snapshot.phase == .paused {
                    activeRun(snapshot, now: context.date)
                } else {
                ScrollView {
                    VStack(spacing: 12) {
                        if let snapshot = link.snapshot {
                            let fresh = snapshot.isFresh(at: context.date)
                            if !fresh || !link.reachable {
                                Label("Last known · refresh to connect", systemImage: "iphone.slash")
                                    .font(.caption2).foregroundStyle(WatchPalette.peach)
                            }
                            content(snapshot, now: context.date)
                                .disabled(!fresh || !link.reachable || link.busy)
                        } else {
                            Image("CoachOliviaAvatar").resizable().scaledToFill().frame(width: 18, height: 18).clipShape(Circle()).accessibilityLabel("Olivia")
                            Text("Let’s connect.").font(.title3.bold())
                            Text("Open Coach Oli on your paired iPhone, then tap Refresh.").font(.caption).multilineTextAlignment(.center)
                        }
                        if link.busy { ProgressView("Waiting for iPhone…") }
                        if !link.feedback.isEmpty { Text(link.feedback).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                        Button { link.refresh() } label: { Label(link.refreshing ? "Refreshing…" : "Refresh", systemImage: "arrow.clockwise") }
                            .buttonStyle(.bordered).disabled(link.refreshing || link.busy)
                        Text("Workouts and audio run on your iPhone.").font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.padding(.horizontal, 4).padding(.bottom, 10)
                }
            }
                }
            .foregroundStyle(WatchPalette.ivory).background(.black).navigationTitle("")
            .toolbar(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingControls) { controls }
            .onAppear { notes = link.snapshot?.notes ?? ""; link.setActive(scenePhase == .active) }
            .onDisappear { link.setActive(false) }
            .onChange(of: scenePhase) { _, phase in link.setActive(phase == .active) }
            .onChange(of: link.snapshot?.runID) { _, _ in
                notes = link.snapshot?.notes ?? ""; effort = 5; saveHealth = false
                endConfirmation = false; skipConfirmation = false
            }
            .alert("Coach Oli", isPresented: Binding(get: { link.error != nil }, set: { if !$0 { link.error = nil } })) {
                Button("OK", role: .cancel) { link.error = nil }
            } message: { Text(link.error ?? "") }

        }.tint(WatchPalette.olive)
    }

    @ViewBuilder
    private func content(_ snapshot: WatchRunSnapshot, now: Date) -> some View {
        switch snapshot.phase {
        case .idle:
            Image("CoachOliviaAvatar").resizable().scaledToFill().frame(width: 18, height: 18).clipShape(Circle()).accessibilityLabel("Olivia")
            Text(snapshot.message).font(.title3.bold()).multilineTextAlignment(.center)
            Text(snapshot.title).font(.headline).multilineTextAlignment(.center)
            if snapshot.sessionID != nil {
                Text(snapshot.environment == "treadmill" ? "Treadmill" : "Outdoor").font(.caption).foregroundStyle(WatchPalette.peach)
                Button("Start run") { link.perform(.start, expectedSessionID: snapshot.sessionID) }.buttonStyle(WatchControlStyle()).disabled(!snapshot.phoneInForeground)
                if !snapshot.phoneInForeground { Text("Open Coach Oli on iPhone to start. Once running, you can lock it.").font(.caption2).foregroundStyle(.secondary) }
            } else { Text("Import a Muse session on your iPhone first.").font(.caption) }
        case .preparing:
            Image("CoachOliviaAvatar").resizable().scaledToFill().frame(width: 18, height: 18).clipShape(Circle()).accessibilityLabel("Olivia")
            ProgressView("Preparing on iPhone…")
            Text(snapshot.message).font(.caption).multilineTextAlignment(.center)
        case .running, .paused:
            activeRun(snapshot, now: now)
        case .summary:
            Image("CoachOliviaAvatar").resizable().scaledToFill().frame(width: 18, height: 18).clipShape(Circle()).accessibilityLabel("Olivia")
            Text(snapshot.message).font(.title3.bold()).multilineTextAlignment(.center)
            metrics(snapshot, elapsed: snapshot.elapsed)
            Picker("Effort: \(effort)/10", selection: $effort) {
                ForEach(1...10, id: \.self) { Text("\($0)/10").tag($0) }
            }
            TextField("Run notes", text: $notes).onChange(of: notes) { _, value in if value.count > 1000 { notes = String(value.prefix(1000)) } }
            Toggle("Save to Health too", isOn: $saveHealth).font(.caption)
            Button("Save run") { link.perform(.save, effort: effort, notes: notes, saveHealth: saveHealth, expectedRunID: snapshot.runID) }.buttonStyle(WatchControlStyle())
            Text("Or review/save on your iPhone.").font(.caption2).foregroundStyle(.secondary)
        case .finishing: ProgressView("Saving on iPhone…")
        }
    }

    private func activeRun(_ snapshot: WatchRunSnapshot, now: Date) -> some View {
        let paused = snapshot.phase == .paused
        let fresh = snapshot.isFresh(at: now) && link.reachable
        let delta = !paused && fresh ? min(2, max(0, now.timeIntervalSince(snapshot.updatedAt))) : 0
        let bpm = link.heartRate.currentBPM(at: now)
        return GeometryReader { geometry in
            let small = geometry.size.height < 205
            let tiny = geometry.size.height < 185
            VStack(spacing: tiny ? 2 : small ? 3 : 6) {
                HStack(spacing: 5) {
                    Text(!fresh ? "LAST KNOWN" : paused ? "PAUSED" : "RUNNING")
                        .font(.system(size: 10, weight: .bold)).foregroundStyle(!fresh || paused ? WatchPalette.peach : .green)
                    Spacer(minLength: 0)
                    Text("\(snapshot.blockNumber)/\(snapshot.blockCount)").font(.system(size: 10)).monospacedDigit()
                }
                Text(snapshot.blockTitle).font(.system(size: tiny ? 10 : 12, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
                if let remaining = snapshot.remainingSeconds {
                    Text(watchClock(max(0, remaining - delta)))
                        .font(.system(size: tiny ? 24 : small ? 32 : 40, weight: .semibold)).monospacedDigit()
                        .minimumScaleFactor(0.6).lineLimit(1)
                        .accessibilityLabel("Interval remaining \(watchClock(max(0, remaining - delta)))")
                } else {
                    Text(String(format: "%.0f / %.0f m", snapshot.blockDistance, snapshot.targetDistance ?? 0))
                        .font(.system(size: tiny ? 22 : small ? 25 : 30, weight: .semibold)).monospacedDigit()
                        .minimumScaleFactor(0.6).lineLimit(1)
                        .accessibilityLabel("Interval distance \(Int(snapshot.blockDistance)) of \(Int(snapshot.targetDistance ?? 0)) meters")
                }
                HStack {
                    Text("SESSION").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                    Spacer()
                    Text(snapshot.sessionProgress.map { "\(Int(($0 * 100).rounded(.down)))%" } ?? "—")
                        .font(.system(size: 11, weight: .semibold)).monospacedDigit()
                }
                ProgressView(value: snapshot.sessionProgress ?? 0).tint(WatchPalette.peach)
                    .accessibilityLabel("Total session progress")
                    .accessibilityValue(snapshot.sessionProgress.map { "\(Int(($0 * 100).rounded(.down))) percent" } ?? "Update the iPhone app")
                HStack(alignment: .top, spacing: 4) {
                    compactMetric(watchClock(snapshot.elapsed + delta), label: "TIME")
                    Spacer(minLength: 0)
                    compactMetric(String(format: "%.2f", snapshot.distance / 1000), label: "KM")
                    Spacer(minLength: 0)
                    VStack(spacing: 1) {
                        HStack(spacing: 2) {
                            Image(systemName: "heart.fill").font(.system(size: 9)).foregroundStyle(WatchPalette.peach)
                            Text(bpm.map { String(Int($0.rounded())) } ?? "—")
                                .font(.system(size: 17, weight: .semibold)).monospacedDigit()
                        }
                        Text("BPM").font(.system(size: 8)).foregroundStyle(.secondary)
                    }.accessibilityElement(children: .ignore)
                        .accessibilityLabel(bpm.map { "Heart rate \(Int($0.rounded())) beats per minute" } ?? "Heart rate unavailable")
                }
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Button {
                        link.perform(paused ? .resume : .pause, expectedRunID: snapshot.runID)
                    } label: {
                        Label(link.busy ? "Sending" : paused ? "Resume" : "Pause", systemImage: paused ? "play.fill" : "pause.fill")
                            .font(.system(size: 13, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 44)
                    }.buttonStyle(.plain).background(WatchPalette.olive, in: RoundedRectangle(cornerRadius: 3))
                        .disabled(!fresh || link.busy)
                    Button { showingControls = true } label: {
                        Image(systemName: "ellipsis").font(.headline).frame(width: 44, height: 44)
                    }.buttonStyle(.plain).background(WatchPalette.olive.opacity(0.5), in: RoundedRectangle(cornerRadius: 3))
                        .accessibilityLabel("More controls and connection details")
                }
            }.padding(.horizontal, 3).padding(.bottom, 2)
        }
    }
    private func compactMetric(_ value: String, label: String) -> some View {
        VStack(spacing: 1) {
            Text(value).font(.system(size: 16, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.system(size: 8)).foregroundStyle(.secondary)
        }.accessibilityElement(children: .combine)
    }
    private var controls: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    if let snapshot = link.snapshot {
                        Text(snapshot.title).font(.headline).multilineTextAlignment(.center)
                        Text(snapshot.message).font(.caption)
                        Text(link.heartRate.status).font(.caption2).foregroundStyle(WatchPalette.peach)
                        if snapshot.sessionProgress == nil {
                            Text("Update Coach Oli on iPhone too to see total session progress.").font(.caption2)
                        }
                        if snapshot.phase == .running || snapshot.phase == .paused {
                            Button("Retry heart-rate sensor") { link.heartRate.retry(snapshot) }
                                .disabled(!snapshot.isFresh(at: Date()) || !link.reachable)
                        }
                        Button("Replay Olivia", systemImage: "speaker.wave.2") {
                            showingControls = false
                            link.perform(.replay, expectedRunID: snapshot.runID, expectedBlockID: snapshot.blockID)
                        }.disabled(snapshot.phase != .running || !snapshot.hasGuidance || !snapshot.isFresh(at: Date()) || !link.reachable || link.busy)
                        Button("Next interval", systemImage: "forward.end") {
                            confirmedRunID = snapshot.runID; confirmedBlockID = snapshot.blockID
                            skipConfirmation = true
                        }.disabled(snapshot.phase != .running || !snapshot.isFresh(at: Date()) || !link.reachable || link.busy)
                        Button("End run", role: .destructive) {
                            confirmedRunID = snapshot.runID; endConfirmation = true
                        }.disabled(!snapshot.isFresh(at: Date()) || !link.reachable || link.busy || (snapshot.phase != .running && snapshot.phase != .paused))
                    }
                    Button { link.refresh() } label: { Label(link.refreshing ? "Refreshing…" : "Refresh", systemImage: "arrow.clockwise") }
                        .disabled(link.refreshing || link.busy)
                    if !link.feedback.isEmpty { Text(link.feedback).font(.caption2) }
                    Text("iPhone runs the session and audio. Watch measures heart rate while connected; the sensor workout is not saved separately.").font(.caption2).foregroundStyle(.secondary)
                }.buttonStyle(.bordered).padding(.horizontal, 4)
            }.navigationTitle("Controls").navigationBarTitleDisplayMode(.inline)
                .confirmationDialog("End this run on your iPhone?", isPresented: $endConfirmation, titleVisibility: .visible) {
                    Button("End run", role: .destructive) {
                        showingControls = false; link.perform(.end, expectedRunID: confirmedRunID)
                    }
                }
                .confirmationDialog("Skip the current interval?", isPresented: $skipConfirmation, titleVisibility: .visible) {
                    Button("Next interval") {
                        showingControls = false; link.perform(.skip, expectedRunID: confirmedRunID, expectedBlockID: confirmedBlockID)
                    }
                }
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { showingControls = false } } }
        }.tint(WatchPalette.olive)
    }
    private func metrics(_ snapshot: WatchRunSnapshot, elapsed: Double) -> some View {
        HStack {
            VStack { Text(String(format: "%.2f km", snapshot.distance / 1000)).font(.headline); Text("distance").font(.caption2).foregroundStyle(.secondary) }
            Spacer(minLength: 5)
            VStack { Text(watchClock(elapsed)).font(.headline.monospacedDigit()); Text("elapsed").font(.caption2).foregroundStyle(.secondary) }
        }.accessibilityElement(children: .combine)
    }
    private func watchClock(_ seconds: Double) -> String {
        let value = Int(max(0, min(seconds.isFinite ? seconds : 0, 8640000)))
        return value >= 3600 ? String(format: "%d:%02d:%02d", value / 3600, value / 60 % 60, value % 60) : String(format: "%02d:%02d", value / 60, value % 60)
    }
}
