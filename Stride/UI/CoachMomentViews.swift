import SwiftUI
import UIKit

struct CoachAvatar: View {
    var size: CGFloat = 34
    var body: some View {
        Image("CoachOliviaAvatar").resizable().scaledToFill().frame(width: size, height: size)
            .clipShape(Circle()).accessibilityLabel("Olivia")
    }
}
struct CoachMomentArtwork: View {
    let kind: CoachMomentKind
    var body: some View {
        GeometryReader { geo in
            Image(kind.asset).resizable().scaledToFill().frame(width: geo.size.width, height: geo.size.height).clipped()
                .overlay(LinearGradient(colors: [.black.opacity(0.10), .black.opacity(0.25), .black.opacity(0.92)], startPoint: .top, endPoint: .bottom))
        }.accessibilityHidden(true)
    }
}
struct RunMomentOverlay: View {
    let moment: CoachMoment
    let dismiss: () -> Void
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            CoachMomentArtwork(kind: moment.kind)
            VStack(alignment: .leading, spacing: 12) {
                Text("COACH OLI").font(.caption.bold()).tracking(2)
                Text(moment.title).font(.largeTitle.bold())
                Text(moment.detail).font(.headline)
                if moment.kind == .departure {
                    Button("Begin / show run", action: dismiss).buttonStyle(.borderedProminent).tint(OliviaTheme.primaryButton)
                }
            }.padding(24).foregroundStyle(.white)
        }
        .allowsHitTesting(moment.kind == .departure)
        .accessibilityElement(children: .contain)
    }
}

struct CoachMessagePlayer: View {
    @EnvironmentObject private var audio: AudioService
    @EnvironmentObject private var runner: SessionRunner
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let message: CoachMessage
    var body: some View {
        ZStack {
            OliviaTheme.ivory.ignoresSafeArea()
            if message.moment == .climb && message.kind != .milestone {
                CoachFinishArtwork()
            } else {
                CoachMomentArtwork(kind: message.moment).ignoresSafeArea()
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack { CoachAvatar(); Text("OLIVIA").font(.caption.bold()); Spacer(); Button("Done") { dismiss() } }
                    Spacer(minLength: 160)
                    Text(message.title).font(.largeTitle.bold())
                    Text(message.text).font(.title3)
                    if let id = message.runID, let run = store.data.history.first(where: { $0.id == id }) {
                        Text("\(String(format: "%.2f km", run.distanceMeters / 1000)) · \(clockText(run.elapsedSeconds)) · effort \(run.effort)/10").font(.headline)
                    }
                    if let id = message.audioID, let url = store.audioURL(id) {
                        Button(audio.isPlaying ? "Stop note" : "Play Olivia’s note", systemImage: audio.isPlaying ? "stop.fill" : "play.fill") {
                            if audio.isPlaying { audio.stop() } else { audio.play(url, purpose: .note) }
                        }.buttonStyle(.borderedProminent).tint(OliviaTheme.primaryButton).disabled(runner.active)
                    }
                }.padding(24).foregroundStyle(.white)
            }
        }.preferredColorScheme(.dark)
            .onAppear { if !runner.active, let id = message.audioID, let url = store.audioURL(id) { audio.play(url, purpose: .note) } }
            .onDisappear { if !runner.active { audio.stop() } }
    }
}
struct CoachMessagePreview: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let draft: CoachMessageDraft
    var body: some View {
        NavigationStack {
            List {
                StoreErrorNotice()
                Section("Olivia’s message") {
                    Text(draft.manifest.message.title).font(.title2.bold())
                    Text(draft.manifest.message.text)
                    Text(draft.audio.isEmpty ? "Text and image · silent" : "Includes Olivia’s audio note").font(.caption)
                    if let id = draft.manifest.message.runID, !store.data.history.contains(where: { $0.id == id }) {
                        Text("The linked run is not in this phone’s recorded history. No run measurements will be created.").font(.footnote)
                    }
                }
                Button("Import message") { if store.importCoachMessage(draft) { dismiss() } }.buttonStyle(RunButtonStyle())
            }.oliviaSurface().navigationTitle("Message preview").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

/// Reserved for the supplied, approved running-finish photo. No substitute is selected.
/// Fit preserves the full head and feet; no full-bleed cropping of the incoming 9:16 asset.
struct CoachFinishArtwork: View {
    var body: some View {
        if let image = UIImage(named: "MomentFinish") {
            Image(uiImage: image).resizable().scaledToFit()
                .aspectRatio(9.0 / 16.0, contentMode: .fit)
                .accessibilityLabel("Olivia after a run")
        }
    }
}
