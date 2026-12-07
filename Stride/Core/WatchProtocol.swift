import Foundation

enum WatchRunPhase: String, Codable {
    case idle, preparing, running, paused, summary, finishing
}

struct WatchRunSnapshot: Codable {
    var schemaVersion = 1
    var phoneEpoch: UUID
    var sequence: Int
    var updatedAt: Date
    var runID: UUID?
    var phase: WatchRunPhase
    var phoneInForeground: Bool
    var sessionID: UUID?
    var title: String
    var environment: String
    var blockID: UUID?
    var blockTitle: String
    var blockNumber: Int
    var blockCount: Int
    var elapsed: Double
    var distance: Double
    var remainingSeconds: Double?
    var blockDistance: Double
    var targetDistance: Double?
    var hasGuidance: Bool
    var completed: Bool
    var message: String
    var notes: String
    var sessionProgress: Double? = nil

    func isFresh(at now: Date) -> Bool {
        let age = now.timeIntervalSince(updatedAt)
        return schemaVersion == 1 && age >= -5 && age <= 10
    }
}

enum WatchAction: String, Codable { case refresh, start, pause, resume, replay, skip, end, save }

struct WatchRequest: Codable {
    var schemaVersion = 1
    var id = UUID()
    var issuedAt: Date
    var action: WatchAction
    var phoneEpoch: UUID?
    var runID: UUID?
    var sessionID: UUID?
    var blockID: UUID?
    var effort: Int?
    var notes: String?
    var saveHealth: Bool?
}

struct WatchReply: Codable {
    var requestID: UUID
    var accepted: Bool
    var message: String
    var snapshot: WatchRunSnapshot
}

enum WatchWire {
    static var encoder: JSONEncoder {
        let value = JSONEncoder(); value.dateEncodingStrategy = .millisecondsSince1970; return value
    }
    static var decoder: JSONDecoder {
        let value = JSONDecoder(); value.dateDecodingStrategy = .millisecondsSince1970; return value
    }
}

/// Shared guardrails: late/offline commands must never affect a different run.
enum WatchCommandGate {
    static func rejection(_ request: WatchRequest, snapshot: WatchRunSnapshot, now: Date) -> String? {
        guard request.schemaVersion == 1 else { return "Update Coach Oli on both devices." }
        let age = now.timeIntervalSince(request.issuedAt)
        guard age >= -5, age <= 15 else { return "This request expired. Refresh and try again." }
        if request.action == .refresh { return nil }
        guard request.phoneEpoch == snapshot.phoneEpoch else { return "Coach Oli restarted on iPhone. Refresh before controlling this run." }
        if request.action == .start {
            guard snapshot.phase == .idle, request.sessionID != nil, request.sessionID == snapshot.sessionID else {
                return "The scheduled session changed, or another run is active. Refresh first."
            }
            return snapshot.phoneInForeground ? nil : "Open Coach Oli on your iPhone to start the workout."
        }
        guard let runID = snapshot.runID, request.runID == runID else { return "This request belongs to a different run. Refresh first." }
        switch request.action {
        case .pause: return snapshot.phase == .running ? nil : "This run is not running."
        case .resume: return snapshot.phase == .paused ? nil : "This run is not paused."
        case .replay, .skip:
            guard snapshot.phase == .running else { return "Resume the run first." }
            guard let blockID = snapshot.blockID, request.blockID == blockID else { return "The interval changed. Refresh first." }
            if request.action == .replay && !snapshot.hasGuidance { return "No audio is assigned to this interval." }
            return nil
        case .end: return snapshot.phase == .running || snapshot.phase == .paused ? nil : "There is no active run to end."
        case .save:
            guard snapshot.phase == .summary else { return "End the run before saving." }
            guard let effort = request.effort, (1...10).contains(effort), (request.notes?.count ?? 0) <= 1000 else { return "Effort must be 1–10; notes must be at most 1,000 characters." }
            return nil
        case .refresh, .start: return nil
        }
    }
}

struct WatchReceipt: Equatable {
    var accepted: Bool
    var message: String
}

struct WatchRequestLedger {
    private var receipts: [UUID: WatchReceipt] = [:]
    private var order: [UUID] = []
    init() {}
    func receipt(for id: UUID) -> WatchReceipt? { receipts[id] }
    mutating func remember(id: UUID, accepted: Bool, message: String) {
        guard receipts[id] == nil else { return }
        receipts[id] = WatchReceipt(accepted: accepted, message: message); order.append(id)
        if order.count > 64 { receipts.removeValue(forKey: order.removeFirst()) }
    }
}

/// Sensor display values must never present an old or malformed reading as live.
struct WatchHeartRateValue {
    let bpm: Double
    let sampledAt: Date
    func currentBPM(at now: Date) -> Double? {
        let age = now.timeIntervalSince(sampledAt)
        guard bpm.isFinite, (20...300).contains(bpm), age >= -5, age <= 15 else { return nil }
        return bpm
    }
}
