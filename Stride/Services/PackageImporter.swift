import Foundation
import AVFoundation

final class SessionPackageDraft: Identifiable {
    let id = UUID()
    let manifest: SessionPackageManifest
    let directory: URL
    let audio: [AudioAsset]
    init(manifest: SessionPackageManifest, directory: URL, audio: [AudioAsset]) {
        self.manifest = manifest; self.directory = directory; self.audio = audio
    }
    deinit { try? FileManager.default.removeItem(at: directory) }

    static func load(from source: URL) throws -> SessionPackageDraft {
        let access = source.startAccessingSecurityScopedResource()
        defer { if access { source.stopAccessingSecurityScopedResource() } }
        let attributes = try FileManager.default.attributesOfItem(atPath: source.path)
        let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        guard size <= Int64(SafeZIP.maxArchive) else {
            throw PlanError.invalid("Choose a session ZIP smaller than 200 MB.")
        }
        let archive = try SafeZIP(data: Data(contentsOf: source, options: .mappedIfSafe))
        let manifest = try JSONCodec.decoder.decode(SessionPackageManifest.self,
            from: archive.extract("session.json", limit: 256_000)).validated()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            var assets: [AudioAsset] = []
            for item in manifest.audio {
                let bytes = try archive.extract(item.path, limit: 100_000_000)
                let filename = item.id.uuidString + "." + (item.path as NSString).pathExtension.lowercased()
                let destination = directory.appendingPathComponent(filename)
                try bytes.write(to: destination, options: .atomic)
                let player = try AVAudioPlayer(contentsOf: destination)
                guard player.duration.isFinite, player.duration > 0 else { throw PlanError.invalid("Unplayable audio: \(item.name)") }
                assets.append(AudioAsset(id: item.id, name: item.name, filename: filename, duration: player.duration))
            }
            return SessionPackageDraft(manifest: manifest, directory: directory, audio: assets)
        } catch { try? FileManager.default.removeItem(at: directory); throw error }
    }
}

extension AppStore {
    @discardableResult
    func importPackage(_ draft: SessionPackageDraft) -> Bool {
        var copied: [URL] = []
        do {
            var replacements: [UUID: UUID] = [:]
            var assets: [AudioAsset] = []
            for original in draft.audio {
                let id = UUID()
                replacements[original.id] = id
                let filename = id.uuidString + "." + (original.filename as NSString).pathExtension
                let destination = audioDirectory.appendingPathComponent(filename)
                try FileManager.default.copyItem(at: draft.directory.appendingPathComponent(original.filename), to: destination)
                copied.append(destination)
                try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: destination.path)
                assets.append(AudioAsset(id: id, name: original.name, filename: filename, duration: original.duration))
            }
            var session = draft.manifest.session
            if let path = session.briefingPackagePath, let item = draft.manifest.audio.first(where: { $0.path == path }) {
                session.briefingAudioID = replacements[item.id]
            } else if let id = session.briefingAudioID { session.briefingAudioID = replacements[id] }
            for index in session.blocks.indices {
                if let id = session.blocks[index].audioID { session.blocks[index].audioID = replacements[id] }
            }
            guard update({ next in
                next.audio += assets
                next.sessions.removeAll { $0.id == session.id }
                next.sessions.append(session)
            }) else {
                copied.forEach { try? FileManager.default.removeItem(at: $0) }; return false
            }
            notice = "Imported \(session.title) with \(assets.count) audio clips"
            return true
        } catch {
            copied.forEach { try? FileManager.default.removeItem(at: $0) }
            self.error = "Session import failed: \(error.localizedDescription)"
            return false
        }
    }
}
