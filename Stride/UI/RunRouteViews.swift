import SwiftUI
import MapKit

struct RunRouteMap: View {
    let segments: [GPSRouteSegment]
    var isLive = false
    private var points: [GPSRoutePoint] { segments.flatMap(\.points).filter(\.isValid) }
    private func coordinate(_ point: GPSRoutePoint) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude)
    }
    var body: some View {
        Map(initialPosition: .automatic) {
            ForEach(segments) { segment in
                let values = segment.points.filter(\.isValid)
                if values.count >= 2 {
                    MapPolyline(coordinates: values.map(coordinate)).stroke(OliviaTheme.olive, lineWidth: 5)
                }
            }
            if let first = points.first {
                Marker("Start", systemImage: "figure.run", coordinate: coordinate(first)).tint(OliviaTheme.olive)
            }
            if points.count > 1, let last = points.last {
                Marker(isLive ? "Current" : "Finish", systemImage: isLive ? "location.fill" : "flag.checkered", coordinate: coordinate(last)).tint(OliviaTheme.danger)
            }
        }
        .mapStyle(.standard(elevation: .flat))
        .mapControls { MapCompass(); MapScaleView() }
        .accessibilityLabel("Recorded GPS route, \(points.count) points in \(segments.count) segments")
    }
}

struct RunRouteSection: View {
    let environment: RunEnvironment
    let segments: [GPSRouteSegment]?
    var truncated = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if environment == .treadmill {
                Label("Indoor run — no GPS route", systemImage: "figure.run.treadmill").foregroundStyle(OliviaTheme.charcoal)
            } else if let segments, segments.contains(where: { !$0.points.isEmpty }) {
                RunRouteMap(segments: segments).frame(height: 260).clipShape(RoundedRectangle(cornerRadius: 3))
                NavigationLink { RunMapScreen(title: "Your route", segments: segments) } label: { Label("Open full map", systemImage: "map") }
                if truncated { Text("The route reached its point limit; this map is partial.").font(.caption).foregroundStyle(OliviaTheme.danger) }
                Text("Breaks in the line represent pauses or GPS gaps.").font(.caption).foregroundStyle(OliviaTheme.charcoal)
            } else {
                Label("No saved GPS route", systemImage: "map").font(.headline)
                Text(segments == nil ? "Earlier versions saved distance totals without route coordinates. Those routes cannot be reconstructed from the total alone." : "No usable GPS positions were captured for this run.")
                    .font(.footnote).foregroundStyle(OliviaTheme.charcoal)
            }
        }
    }
}

struct RunMapScreen: View {
    let title: String
    let segments: [GPSRouteSegment]
    var body: some View {
        RunRouteMap(segments: segments).ignoresSafeArea(edges: .bottom)
            .oliviaSurface().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}

struct LiveRunMapScreen: View {
    @EnvironmentObject private var runner: SessionRunner
    var body: some View {
        Group {
            if runner.routeSegments.contains(where: { !$0.points.isEmpty }) {
                RunRouteMap(segments: runner.routeSegments, isLive: runner.state == .running || runner.state == .paused)
            }
            else { ContentUnavailableView("Waiting for GPS", systemImage: "location", description: Text("Your route appears when usable positions arrive.")) }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                Text("\(clockText(runner.elapsed)) · \(String(format: "%.2f km", runner.distance / 1000))")
                    .font(.headline.monospacedDigit())
                if runner.state == .running {
                    Button("Pause run") { runner.pause() }.buttonStyle(RunButtonStyle())
                } else if runner.state == .paused {
                    Button("Resume run") { runner.resume() }.buttonStyle(RunButtonStyle())
                }
            }.padding().frame(maxWidth: .infinity).background(OliviaTheme.ivory)
        }
        .oliviaSurface().navigationTitle(runner.active ? "Live route" : "Your route").navigationBarTitleDisplayMode(.inline)
    }
}

struct RunHistoryDetail: View {
    @EnvironmentObject private var store: AppStore
    let record: RunRecord
    private var savedRecord: RunRecord { store.data.history.first { $0.id == record.id } ?? record }
    @State private var confirmingCompletion = false
    @State private var routeExport: URL?
    var body: some View {
        let record = savedRecord
        Form {
            Section("GPS route") {
                RunRouteSection(environment: record.environment, segments: record.routeSegments, truncated: record.routeTruncated ?? false)
            }
            Section("Run") {
                LabeledContent("Date", value: record.startedAt.formatted())
                LabeledContent("Environment", value: record.environment.title)
                LabeledContent("Active time", value: clockText(record.elapsedSeconds))
                LabeledContent("Distance", value: String(format: "%.2f km", record.distanceMeters / 1000))
                if record.distanceMeters > 50 {
                    LabeledContent("Whole-session pace", value: "\(clockText(record.elapsedSeconds / (record.distanceMeters / 1000))) /km")
                }
                LabeledContent("Result", value: record.finished ? "Plan finished" : "Ended early / interrupted")
                LabeledContent("Intervals completed", value: "\(record.completedBlocks)/\(record.plannedBlocks)")
                LabeledContent("Intervals skipped", value: "\(record.skippedBlocks)")
                LabeledContent("Effort", value: "\(record.effort)/10")
                LabeledContent("Saved to Health", value: record.healthSaved ? "Yes" : "No")
                if let reason = record.completionReason, reason == "runner_confirmed_final_cooldown" {
                    Text("Runner confirmed completion during final cool-down. Measured intervals are unchanged.").font(.caption)
                }
                if !record.notes.isEmpty { Text(record.notes) }
                if !record.finished, record.skippedBlocks == 0,
                   record.completedBlocks == record.plannedBlocks - 1,
                   let planned = store.data.sessions.first(where: { $0.id == record.sessionID }),
                   planned.blocks.count == record.plannedBlocks,
                   planned.blocks.last?.resolvedActivity == .cooldown {
                    Button("Mark run complete") { confirmingCompletion = true }
                    Text("Based on the saved plan, only the final cool-down was unfinished. Confirm only if that matches your run.").font(.caption)
                }
            }
            if let session = store.data.sessions.first(where: { $0.id == record.sessionID }) {
                Section { NavigationLink { SessionAudioView(session: session) } label: { Label("Guidance for this run", systemImage: "waveform") } }
            }
            Section("Coaching metrics") {
                if let seconds = record.runBlockElapsedSeconds {
                    LabeledContent("Running time", value: clockText(seconds))
                }
                if let meters = record.runBlockDistanceMeters {
                    LabeledContent("Running distance", value: String(format: "%.2f km", meters / 1000))
                    if meters > 50, let seconds = record.runBlockElapsedSeconds {
                        LabeledContent("Running pace (estimated)", value: "\(clockText(seconds / (meters / 1000))) /km")
                    }
                }
                LabeledContent("Average heart rate", value: record.heartRateAverageBPM.map { String(format: "%.0f bpm", $0) } ?? "Unavailable")
                LabeledContent("Max heart rate", value: record.heartRateMaxBPM.map { String(format: "%.0f bpm", $0) } ?? "Unavailable")
                Text(record.resolvedHeartRateStatus.explanation).font(.footnote)
                if let count = record.heartRateSamples?.count { LabeledContent("HR measurements", value: String(count)) }
                if let note = record.heartRateHealthNote { Text(note).font(.footnote) }
                LabeledContent("Elevation gain (GPS estimate)", value: record.elevationGainMeters.map { String(format: "%.0f m", $0) } ?? "Unavailable")
                LabeledContent("Audio clips cut short", value: record.audioClipsCutOff.map { String($0) } ?? "Unavailable")
                if record.blocks == nil { Text("This older run has no recorded interval metrics.").font(.caption) }
            }
            if let blocks = record.blocks {
                Section("Interval results") {
                    ForEach(blocks) { block in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(block.title).font(.headline)
                            Text("\(block.activity.rawValue.capitalized) · \(block.completed ? "Completed" : block.skipped ? "Skipped" : "Not completed") · \(clockText(block.elapsedSeconds))")
                            if let meters = block.distanceMeters { Text(String(format: "%.0f m (estimated)", meters)).font(.caption) }
                        }
                    }
                }
            }
            if record.routeSegments?.contains(where: { !$0.points.isEmpty }) == true {
                Section("Share route") {
                    Text("GPX contains exact GPS positions and timestamps. Coaching-summary exports omit these route points.").font(.footnote).foregroundStyle(OliviaTheme.charcoal)
                    Button("Prepare GPX route") { routeExport = store.exportGPX(record) }
                    if let routeExport { ShareLink("Share GPX route", item: routeExport) }
                }
            }
        }.confirmationDialog("Confirm this run was complete apart from the final cool-down?", isPresented: $confirmingCompletion, titleVisibility: .visible) {
            Button("Mark run complete") {
                _ = store.update { data in
                    if let index = data.history.firstIndex(where: { $0.id == record.id }) {
                        data.history[index].confirmCooldownCompletion()
                    }
                }
            }
        }.oliviaSurface().navigationTitle(record.title).navigationBarTitleDisplayMode(.inline)
    }
}
