import Foundation

enum TrainingPhase: String, Codable, CaseIterable { case warmup, main, cooldown
    var title: String { switch self { case .warmup: return "Warm-up"; case .main: return "Main set"; case .cooldown: return "Cool-down" } }
}
extension TrainingBlock {
    var resolvedPhase: TrainingPhase {
        if let phase { return phase }
        switch resolvedActivity { case .warmup: return .warmup; case .cooldown: return .cooldown; default: return .main }
    }
}
enum CoachMomentKind: String, Codable, CaseIterable {
    case departure, nextStation, recovery, climb
    var asset: String { switch self { case .departure: return "MomentDeparture"; case .nextStation: return "MomentNextStation"; case .recovery: return "MomentRecovery"; case .climb: return "MomentClimb" } }
}
struct CoachMoment: Identifiable {
    let id = UUID()
    var kind: CoachMomentKind
    var title: String
    var detail: String
    var expiresAt: Date
}
enum CoachMessageKind: String, Codable, CaseIterable { case restDay, recap, milestone }
struct CoachMessage: Codable, Identifiable {
    var id: UUID
    var createdAt: Date
    var title: String
    var text: String
    var kind: CoachMessageKind
    var moment: CoachMomentKind
    var runID: UUID?
    var audioID: UUID?
    var validFrom: Date?
    var expiresAt: Date?
    func isAvailable(at now: Date) -> Bool {
        now >= (validFrom ?? createdAt) && expiresAt.map { now < $0 } != false
    }
    func validated() throws -> CoachMessage {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, title.count <= 200,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, text.count <= 10000,
              createdAt.timeIntervalSince1970.isFinite else { throw PlanError.invalid("A coach message needs a title, text and valid date.") }
        if let validFrom, !validFrom.timeIntervalSince1970.isFinite { throw PlanError.invalid("Invalid message start date.") }
        if let expiresAt, expiresAt <= (validFrom ?? createdAt) { throw PlanError.invalid("Message expiry must follow its start.") }
        if kind == .recap && runID == nil { throw PlanError.invalid("A recap must identify its actual runID.") }
        return self
    }
}
struct CoachMessageManifest: Codable {
    var schemaVersion: Int
    var packageType: String
    var packageID: UUID
    var message: CoachMessage
    var audio: [PackageAudio]
    func validated() throws -> CoachMessageManifest {
        guard schemaVersion == 1, packageType == "stride.coach-message", audio.count <= 1 else { throw PlanError.invalid("Expected a version-1 coach-message ZIP with at most one audio file.") }
        _ = try message.validated()
        if let id = message.audioID, !audio.contains(where: { $0.id == id }) { throw PlanError.invalid("Message audioID is not listed in audio.") }
        for item in audio {
            guard !item.name.isEmpty, item.name.count <= 200, item.path.hasPrefix("audio/"), SafeZIP.safePath(item.path),
                  ["mp3","m4a","wav","caf","aiff","aif"].contains((item.path as NSString).pathExtension.lowercased()) else { throw PlanError.invalid("Message audio must be a supported file inside audio/.") }
        }
        return self
    }
}
extension PlannedSession {
    var briefingPackagePath: String? {
        guard let briefingAudio, !briefingAudio.isEmpty else { return nil }
        return briefingAudio.hasPrefix("audio/") ? briefingAudio : "audio/" + briefingAudio
    }
}
