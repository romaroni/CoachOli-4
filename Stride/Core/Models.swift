import Foundation

struct TrainingGoal: Codable, Equatable {
    var title: String
    var targetDate: Date
    var distanceKM: Double
}

enum RunEnvironment: String, Codable, CaseIterable {
    case outdoor, treadmill
    var title: String { self == .outdoor ? "Outdoor" : "Treadmill" }
}

struct TrainingBlock: Codable, Identifiable, Equatable {
    var id: UUID
    var title: String
    var durationSeconds: Double?
    var distanceMeters: Double?
    var instruction: String
    var audioID: UUID?
    var activity: BlockActivity?
    var phase: TrainingPhase? = nil

    init(id: UUID = UUID(), title: String, durationSeconds: Double? = nil,
         distanceMeters: Double? = nil, instruction: String = "", audioID: UUID? = nil, activity: BlockActivity? = nil, phase: TrainingPhase? = nil) {
        self.id = id; self.title = title; self.durationSeconds = durationSeconds
        self.distanceMeters = distanceMeters; self.instruction = instruction; self.audioID = audioID; self.activity = activity; self.phase = phase
    }

    var targetDescription: String {
        if let seconds = durationSeconds { return clockText(seconds) }
        return String(format: "%.2f km", (distanceMeters ?? 0) / 1000)
    }
}

struct PlannedSession: Codable, Identifiable, Equatable {
    var id: UUID
    var title: String
    var scheduledDate: Date
    var environment: RunEnvironment
    var notes: String
    var blocks: [TrainingBlock]
    var plannedStartTime: String?
    var briefingAudio: String? = nil
    var briefingAudioID: UUID? = nil
    init(id: UUID = UUID(), title: String, scheduledDate: Date, environment: RunEnvironment,
         notes: String = "", blocks: [TrainingBlock], plannedStartTime: String? = nil) {
        self.id = id; self.title = title; self.scheduledDate = scheduledDate
        self.environment = environment; self.notes = notes; self.blocks = blocks; self.plannedStartTime = plannedStartTime
    }
}

struct PlanEnvelope: Codable {
    var schemaVersion: Int
    var goal: TrainingGoal?
    var sessions: [PlannedSession]

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: ExportKey.self)
        try c.encode(schemaVersion, forKey: ExportKey("schemaVersion"))
        try c.encode(goal, forKey: ExportKey("goal"))
        try c.encode(sessions, forKey: ExportKey("sessions"))
    }

    func validated() throws -> PlanEnvelope {
        guard schemaVersion == 1 else { throw PlanError.invalid("Unsupported plan version. Expected version 1.") }
        guard sessions.count <= 500 else { throw PlanError.invalid("A plan can contain at most 500 sessions.") }
        if let goal {
            guard !goal.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  goal.distanceKM.isFinite, goal.distanceKM > 0, goal.distanceKM <= 1000 else {
                throw PlanError.invalid("Goal needs a title and a distance between 0 and 1,000 km.")
            }
        }
        guard Set(sessions.map(\.id)).count == sessions.count else { throw PlanError.invalid("Duplicate session IDs.") }
        for session in sessions {
            if let path = session.briefingPackagePath, !SafeZIP.safePath(path) || !path.hasPrefix("audio/") {
                throw PlanError.invalid("Briefing audio must be a relative file inside audio/.")
            }
            if let time = session.plannedStartTime, !PlannedSession.isValidStartTime(time) {
                throw PlanError.invalid("Planned start time must use local 24-hour HH:mm, for example 08:20.")
            }
            guard !session.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !session.blocks.isEmpty, session.blocks.count <= 200,
                  Set(session.blocks.map(\.id)).count == session.blocks.count else {
                throw PlanError.invalid("Each session needs a title and 1–200 uniquely identified blocks.")
            }
            var total = 0.0
            for block in session.blocks {
                guard !block.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw PlanError.invalid("Every block needs a title.") }
                if let seconds = block.durationSeconds {
                    guard block.distanceMeters == nil, seconds.isFinite, seconds >= 5, seconds <= 86400 else {
                        throw PlanError.invalid("Timed blocks must be 5 seconds–24 hours, with no distance target.")
                    }
                    total += seconds
                } else {
                    guard let meters = block.distanceMeters, meters.isFinite, meters >= 10, meters <= 100000 else {
                        throw PlanError.invalid("Distance blocks must be 10–100,000 meters, with no time target.")
                    }
                }
            }
            guard total <= 86400 else { throw PlanError.invalid("A session cannot exceed 24 hours of timed blocks.") }
        }
        return self
    }
}

enum PlanError: LocalizedError {
    case invalid(String)
    var errorDescription: String? { if case let .invalid(message) = self { return message }; return nil }
}

struct AudioAsset: Codable, Identifiable {
    var id: UUID
    var name: String
    var filename: String
    var duration: Double
}

struct RunRecord: Codable, Identifiable {
    var id: UUID
    var sessionID: UUID
    var title: String
    var startedAt: Date
    var endedAt: Date
    var environment: RunEnvironment
    var elapsedSeconds: Double
    var distanceMeters: Double
    var completedBlocks: Int
    var skippedBlocks: Int
    var plannedBlocks: Int
    var finished: Bool
    var effort: Int
    var notes: String
    var healthWorkoutID: UUID? = nil
    var healthSaved: Bool
    var routeSegments: [GPSRouteSegment]?
    var routeTruncated: Bool?
    var blocks: [BlockResult]? = nil
    var runBlockDistanceMeters: Double? = nil
    var runBlockElapsedSeconds: Double? = nil
    var heartRateAverageBPM: Double? = nil
    var heartRateMaxBPM: Double? = nil
    var heartRateStatus: HeartRateStatus? = nil
    var heartRateSamples: [RunHeartRateSample]? = nil
    var heartRateActiveWindows: [RunActiveWindow]? = nil
    var heartRateCaptureEnded: Bool? = nil
    var healthHeartRateSampleCount: Int? = nil
    var heartRateHealthNote: String? = nil
    var elevationGainMeters: Double? = nil
    var audioClipsCutOff: Int? = nil
    var completionReason: String? = nil

    /// Coaching summaries omit raw locations; route sharing is a separate action.
    var withoutRoute: RunRecord {
        var copy = self; copy.routeSegments = nil; copy.routeTruncated = nil; return copy
    }
}

struct AppData: Codable {
    var goal: TrainingGoal?
    var sessions: [PlannedSession] = []
    var audio: [AudioAsset] = []
    var history: [RunRecord] = []
    var coachReview: CoachReview?
    var reportedHistory: [ReportedRun]? = nil
    var coachMessages: [CoachMessage]? = nil
    var seenMilestoneKeys: [String]? = nil
    var healthWorkouts: [HealthWorkoutRecord]? = nil
}

enum JSONCodec {
    static var encoder: JSONEncoder {
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]; return encoder
    }
    static var decoder: JSONDecoder {
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601; return decoder
    }
}

func clockText(_ seconds: Double) -> String {
    let safe = seconds.isFinite ? max(0, min(seconds, 8640000)) : 0
    let total = Int(safe)
    return total >= 3600 ? String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
                         : String(format: "%d:%02d", total / 60, total % 60)
}

/// Pure, testable clock. Only active workout time advances intervals.
struct SessionTimeline {
    let blocks: [TrainingBlock]
    private(set) var index = 0
    private(set) var elapsed = 0.0
    private(set) var blockElapsed = 0.0
    private(set) var blockStartDistance = 0.0
    private(set) var paused = true
    private var lastUpdate: Date?
    private(set) var results: [BlockResult] = []
    private var currentDistance = 0.0
    private var distanceObserved = false
    private var distanceSource: String?
    private var lastDistance = 0.0

    var blockResults: [BlockResult] {
        var output = results
        for i in index..<blocks.count {
            let b = blocks[i]
            output.append(BlockResult(id: b.id, title: b.title, activity: b.resolvedActivity,
                completed: false, skipped: false, elapsedSeconds: i == index ? blockElapsed : 0,
                distanceMeters: i == index && distanceObserved ? currentDistance : nil,
                distanceSource: i == index ? distanceSource : nil))
        }
        return output
    }
    mutating func markDistanceSource(_ source: String) {
        distanceObserved = true
        if currentDistance > 0, let existing = distanceSource, existing != source {
            distanceSource = "mixed_interpolated"
        } else { distanceSource = source }
    }
    private mutating func finishBlock(skipped: Bool) {
        guard let b = current else { return }
        results.append(BlockResult(id: b.id, title: b.title, activity: b.resolvedActivity,
            completed: !skipped, skipped: skipped, elapsedSeconds: blockElapsed,
            distanceMeters: distanceObserved ? currentDistance : nil, distanceSource: distanceSource))
        index += 1; blockElapsed = 0; currentDistance = 0
    }
    init(blocks: [TrainingBlock]) { self.blocks = blocks }
    var finished: Bool { index >= blocks.count }
    var current: TrainingBlock? { finished ? nil : blocks[index] }

    mutating func resume(at date: Date) { paused = false; lastUpdate = date }
    mutating func pause(at date: Date, distance: Double) {
        _ = update(at: date, distance: distance); paused = true; lastUpdate = nil
    }
    mutating func skip(distance: Double) {
        guard !finished else { return }
        finishBlock(skipped: true); blockStartDistance = distance; lastDistance = distance
    }

    /// Split delayed updates across boundaries. Distance/time interpolation is an estimate.
    /// Only the newest guidance boundary is reported, preventing bursts of stale audio.
    mutating func update(at date: Date, distance: Double) -> (changed: Bool, lateness: Double) {
        guard !paused, !finished, let lastUpdate else { return (false, 0) }
        let delta = max(0, date.timeIntervalSince(lastUpdate))
        self.lastUpdate = max(date, lastUpdate)
        var seconds = delta
        var meters = max(0, distance - lastDistance)
        lastDistance = max(lastDistance, distance)
        var changed = false
        var lateness = 0.0
        while let block = current {
            var fraction = 1.0
            var completes = false
            if let duration = block.durationSeconds {
                let remaining = max(0, duration - blockElapsed)
                if seconds >= remaining {
                    fraction = seconds > 0 ? remaining / seconds : 0; completes = true
                }
            } else if let target = block.distanceMeters {
                let remaining = max(0, target - currentDistance)
                if meters >= remaining {
                    fraction = meters > 0 ? remaining / meters : 0; completes = true
                }
            }
            let usedSeconds = seconds * fraction
            let usedMeters = meters * fraction
            blockElapsed += usedSeconds; elapsed += usedSeconds; currentDistance += usedMeters
            seconds = max(0, seconds - usedSeconds); meters = max(0, meters - usedMeters)
            if !completes { break }
            let distanceTarget = block.distanceMeters != nil
            finishBlock(skipped: false)
            blockStartDistance = distance - meters
            changed = true
            lateness = distanceTarget && delta > 3 ? delta : seconds
            if seconds == 0 && meters == 0 { break }
        }
        return (changed, lateness)
    }
}
