import Foundation
import AVFoundation

final class CoachMessageDraft: Identifiable {
    let id = UUID()
    let manifest: CoachMessageManifest
    let directory: URL
    let audio: [AudioAsset]
    init(manifest: CoachMessageManifest, directory: URL, audio: [AudioAsset]) { self.manifest = manifest; self.directory = directory; self.audio = audio }
    deinit { try? FileManager.default.removeItem(at: directory) }
    static func load(from url: URL) throws -> CoachMessageDraft {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) <= SafeZIP.maxArchive else { throw PlanError.invalid("Choose a coach-message ZIP under 200 MB.") }
        let zip = try SafeZIP(data: Data(contentsOf: url, options: .mappedIfSafe))
        let manifest = try JSONCodec.decoder.decode(CoachMessageManifest.self, from: zip.extract("message.json", limit: 256000)).validated()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            var audio: [AudioAsset] = []
            for item in manifest.audio {
                let name = item.id.uuidString + "." + (item.path as NSString).pathExtension.lowercased()
                let dest = directory.appendingPathComponent(name)
                try zip.extract(item.path, limit: 100000000).write(to: dest, options: .atomic)
                let player = try AVAudioPlayer(contentsOf: dest)
                guard player.duration.isFinite, player.duration > 0, player.duration <= 300 else { throw PlanError.invalid("Coach-message audio must be playable and at most 5 minutes.") }
                audio.append(AudioAsset(id: item.id, name: item.name, filename: name, duration: player.duration))
            }
            return CoachMessageDraft(manifest: manifest, directory: directory, audio: audio)
        } catch { try? FileManager.default.removeItem(at: directory); throw error }
    }
}
extension AppStore {
    @discardableResult
    func importCoachMessage(_ draft: CoachMessageDraft) -> Bool {
        var copied: [URL] = []
        do {
            var message = draft.manifest.message
            var assets: [AudioAsset] = []
            for item in draft.audio {
                let id = UUID(), name = UUID().uuidString + "." + (item.filename as NSString).pathExtension
                let dest = audioDirectory.appendingPathComponent(name)
                try FileManager.default.copyItem(at: draft.directory.appendingPathComponent(item.filename), to: dest)
                copied.append(dest)
                try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: dest.path)
                assets.append(AudioAsset(id: id, name: item.name, filename: name, duration: item.duration))
                if message.audioID == item.id { message.audioID = id }
            }
            guard update({ data in
                var messages = data.coachMessages ?? []
                messages.removeAll { $0.id == message.id }
                guard messages.count < 500 else { throw PlanError.invalid("Remove an older coach message before importing another.") }
                messages.append(message); data.coachMessages = messages; data.audio += assets
            }) else { copied.forEach { try? FileManager.default.removeItem(at: $0) }; return false }
            notice = "Imported Olivia’s message"; return true
        } catch {
            copied.forEach { try? FileManager.default.removeItem(at: $0) }
            self.error = "Coach message import failed: \(error.localizedDescription)"; return false
        }
    }
}
