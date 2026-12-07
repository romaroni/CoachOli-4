import SwiftUI
import UniformTypeIdentifiers

struct SessionAudioView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var runner: SessionRunner
    @EnvironmentObject private var audio: AudioService
    let session: PlannedSession
    @State private var playing: UUID?
    @State private var importing = false
    private var clips: [AudioAsset] {
        let current = store.data.sessions.first { $0.id == session.id } ?? session
        var seen = Set<UUID>()
        var output = current.blocks.compactMap { block -> AudioAsset? in
            guard let id = block.audioID, seen.insert(id).inserted else { return nil }
            return store.data.audio.first { $0.id == id }
        }
        if let id = current.briefingAudioID, seen.insert(id).inserted, let asset = store.data.audio.first(where: { $0.id == id }) { output.insert(asset, at: 0) }
        return output
    }
    var body: some View {
        List {
            Section(session.title) {
                if clips.isEmpty { Text("No guidance clips assigned yet.") }
                ForEach(clips) { clip in
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(clip.name).font(.headline)
                            Text(clockText(clip.duration)).font(.caption)
                        }
                        Spacer()
                        Button {
                            if playing == clip.id && audio.isPlaying { audio.stop(); playing = nil }
                            else if let url = store.audioURL(clip.id) { playing = clip.id; audio.play(url) }
                        } label: {
                            Image(systemName: playing == clip.id && audio.isPlaying ? "stop.fill" : "play.fill").frame(width: 44, height: 44)
                        }.buttonStyle(.bordered).disabled(runner.state != .idle)
                            .accessibilityLabel(playing == clip.id && audio.isPlaying ? "Stop preview" : "Preview \(clip.name)")
                    }
                }
            }
            Section {
                Button("Import guidance clip") { importing = true }.disabled(runner.state != .idle)
                Text("Assign imported clips to intervals using Edit session.").font(.footnote)
            }
        }.oliviaSurface().navigationTitle("Guidance").navigationBarTitleDisplayMode(.inline)
            .fileImporter(isPresented: $importing, allowedContentTypes: [.audio]) { result in
                do { store.importAudio(try result.get()) } catch { store.error = error.localizedDescription }
            }
            .onDisappear { if runner.state == .idle { audio.stop() } }
    }
}
