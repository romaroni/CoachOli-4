import Foundation
import SwiftUI
import AVFoundation

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var data = AppData()
    @Published var error: String?
    @Published var notice = ""
    let directory: URL
    let audioDirectory: URL
    private let file: URL
    private var locked = false

    init() {
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        directory = root
        audioDirectory = root.appendingPathComponent("Audio", isDirectory: true)
        file = root.appendingPathComponent("stride-data.json")
        do {
            try FileManager.default.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: file.path) {
                data = try JSONCodec.decoder.decode(AppData.self, from: Data(contentsOf: file))
            }
        } catch {
            locked = true
            self.error = "Couldn’t load saved data. Your file is preserved; changes are disabled. \(error.localizedDescription)"
        }
    }

    @discardableResult
    func update(_ change: (inout AppData) throws -> Void) -> Bool {
        do {
            guard !locked else { throw PlanError.invalid("Saved data needs recovery before editing. The original file is preserved.") }
            var next = data
            try change(&next)
            let encoded = try JSONCodec.encoder.encode(next)
            try encoded.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            data = next
            return true
        } catch { self.error = error.localizedDescription; return false }
    }

    func saveSession(_ session: PlannedSession) -> Bool {
        do { _ = try PlanEnvelope(schemaVersion: 1, sessions: [session]).validated() }
        catch { self.error = error.localizedDescription; return false }
        return update {
            $0.sessions.removeAll { $0.id == session.id }; $0.sessions.append(session)
        }
    }

    func merge(_ envelope: PlanEnvelope) -> Bool {
        do { _ = try envelope.validated() }
        catch { self.error = error.localizedDescription; return false }
        return update { next in
            if let goal = envelope.goal { next.goal = goal }
            let incoming = Set(envelope.sessions.map(\.id))
            next.sessions.removeAll { incoming.contains($0.id) }
            next.sessions += envelope.sessions
        }
    }

    func importAudio(_ source: URL) {
        let access = source.startAccessingSecurityScopedResource()
        defer { if access { source.stopAccessingSecurityScopedResource() } }
        let id = UUID()
        let name = id.uuidString + "." + source.pathExtension
        let destination = audioDirectory.appendingPathComponent(name)
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: source.path)
            let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
            guard size <= 200_000_000 else {
                throw PlanError.invalid("Choose an audio file smaller than 200 MB.")
            }
            try FileManager.default.copyItem(at: source, to: destination)
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: destination.path)
            let player = try AVAudioPlayer(contentsOf: destination)
            guard player.duration.isFinite, player.duration > 0 else { throw PlanError.invalid("Audio has no playable duration.") }
            let asset = AudioAsset(id: id, name: source.deletingPathExtension().lastPathComponent,
                                   filename: name, duration: player.duration)
            if update({ $0.audio.append(asset) }) { notice = "Imported \(asset.name)" }
            else { try? FileManager.default.removeItem(at: destination) }
        } catch {
            try? FileManager.default.removeItem(at: destination)
            self.error = "Couldn’t import audio: \(error.localizedDescription)"
        }
    }

    func audioURL(_ id: UUID) -> URL? {
        guard let asset = data.audio.first(where: { $0.id == id }) else { return nil }
        return audioDirectory.appendingPathComponent(asset.filename)
    }

    func removeAudio(_ asset: AudioAsset) {
        if update({ next in
            next.audio.removeAll { $0.id == asset.id }
            for i in next.sessions.indices {
                if next.sessions[i].briefingAudioID == asset.id { next.sessions[i].briefingAudioID = nil }
                for j in next.sessions[i].blocks.indices where next.sessions[i].blocks[j].audioID == asset.id {
                    next.sessions[i].blocks[j].audioID = nil
                }
            }
            for i in (next.coachMessages ?? []).indices {
                if next.coachMessages?[i].audioID == asset.id { next.coachMessages?[i].audioID = nil }
            }
        }) { try? FileManager.default.removeItem(at: audioDirectory.appendingPathComponent(asset.filename)) }
    }

    func exportPlan() -> URL? {
        export(PlanEnvelope(schemaVersion: 1, goal: data.goal, sessions: data.sessions), name: "stride-plan.json")
    }
    func exportHistory() -> URL? { export(CoachingHistoryExport(goal: data.goal, runs: data.history, reportedRuns: data.reportedHistory ?? [], healthWorkouts: data.healthWorkouts ?? []), name: "stride-history.json") }
    func exportCoachRequest() -> URL? {
        let request = CoachReviewRequest(generatedAt: Date(), timezone: TimeZone.current.identifier,
            goal: data.goal, sessions: data.sessions, runs: data.history.map(\.withoutRoute),
            questions: CoachReviewRequest.reviewQuestions, reportedRuns: data.reportedHistory ?? [], healthWorkouts: data.healthWorkouts ?? [])
        return export(request, name: "request-for-olivia.json")
    }
    func exportCoachReview() -> URL? {
        guard let review = data.coachReview else { return nil }
        return export(review, name: "olivia-review.json")
    }
    func importCoachReview(_ review: CoachReview, applyGoal: Bool) -> Bool {
        do { _ = try review.validated() }
        catch { self.error = error.localizedDescription; return false }
        let saved = update {
            $0.coachReview = review
            if applyGoal, let goal = review.goal { $0.goal = goal }
        }
        if saved { notice = "Olivia’s review imported" }
        return saved
    }
    func exportGPX(_ record: RunRecord) -> URL? {
        guard let segments = record.routeSegments, segments.contains(where: { !$0.points.isEmpty }) else {
            error = "This run has no saved GPS route."; return nil
        }
        do {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("stride-route-\(record.id.uuidString).gpx")
            try GPXRouteExport.document(title: record.title, segments: segments).write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch { self.error = error.localizedDescription; return nil }
    }
    func exportAudioIndex() -> URL? { export(data.audio, name: "stride-audio-index.json") }
    private func export<T: Encodable>(_ value: T, name: String) -> URL? {
        do {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            try JSONCodec.encoder.encode(value).write(to: url, options: .atomic)
            return url
        } catch { self.error = error.localizedDescription; return nil }
    }
}
