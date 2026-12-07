import Foundation
import AVFoundation
import Combine

@MainActor
final class AudioService: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var isPlaying = false
    @Published var message = ""
    enum Purpose { case guidance, note }
    private var purpose: Purpose = .guidance
    var duckMusic = true
    var onInterruption: (() -> Void)?
    private var player: AVAudioPlayer?
    private var active = false
    private var sourceURL: URL?
    private var pausedClip: (url: URL, time: TimeInterval)?
    private var observers: [NSObjectProtocol] = []

    override init() {
        super.init()
        observers.append(NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue
            if began { Task { @MainActor in self?.interrupt("Audio interrupted. Resume when ready.") } }
        })
        observers.append(NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let removed = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt) == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
            if removed { Task { @MainActor in self?.interrupt("Headphones disconnected. Resume when ready.") } }
        })
    }

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    func play(_ url: URL, from offset: TimeInterval = 0, purpose: Purpose = .guidance) {
        stop()
        self.purpose = purpose
        do {
            let session = AVAudioSession.sharedInstance()
            var options: AVAudioSession.CategoryOptions = [.mixWithOthers]
            if duckMusic { options.insert(.duckOthers) }
            try session.setCategory(.playback, mode: .default, options: options)
            try session.setActive(true); active = true
            let next = try AVAudioPlayer(contentsOf: url); next.delegate = self; next.prepareToPlay()
            player = next; sourceURL = url
            next.currentTime = min(max(0, offset), next.duration)
            guard next.play() else { throw PlanError.invalid("Audio could not start.") }
            isPlaying = true; message = "Guidance playing"
        } catch { stop(); message = "Audio error: \(error.localizedDescription)" }
    }

    var hasUnfinishedGuidance: Bool {
        guard purpose == .guidance else { return false }
        if let player { return player.isPlaying && player.currentTime < player.duration - 0.1 }
        return pausedClip != nil
    }

    func stop() {
        pausedClip = nil; sourceURL = nil
        player?.stop(); player = nil; isPlaying = false
        if active {
            do {
                try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                active = false
            } catch { message = "Couldn’t release audio: \(error.localizedDescription)" }
        }
    }
    func pauseGuidance() {
        guard let sourceURL, let player else { return }
        let position = (url: sourceURL, time: player.currentTime)
        stop(); pausedClip = position
    }
    func resumeGuidance() {
        guard let pausedClip else { return }
        play(pausedClip.url, from: pausedClip.time, purpose: purpose)
    }
    private func interrupt(_ reason: String) { pauseGuidance(); message = reason; onInterruption?() }
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard self.player === player else { return }
            self.stop(); self.message = flag ? "Guidance finished" : "Guidance playback failed"
        }
    }
    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        let description = error?.localizedDescription ?? "Unknown decoding error"
        Task { @MainActor in
            guard self.player === player else { return }
            self.stop(); self.message = description
        }
    }
}
