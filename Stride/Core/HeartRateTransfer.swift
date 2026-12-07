import Foundation

struct RunHeartRateSample: Codable, Identifiable, Equatable {
    var id: UUID // transport ID, not a fabricated Health sample identifier
    var date: Date
    var bpm: Double
    var valid: Bool { date.timeIntervalSince1970.isFinite && bpm.isFinite && (20...300).contains(bpm) }
    // Preserve subsecond boundaries even though the legacy app JSON date codec uses whole-second ISO dates.
    private enum CodingKeys: String, CodingKey { case id, date, bpm }
    init(id: UUID, date: Date, bpm: Double) { self.id = id; self.date = date; self.bpm = bpm }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        date = Date(timeIntervalSince1970: try c.decode(Double.self, forKey: .date))
        bpm = try c.decode(Double.self, forKey: .bpm)
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(date.timeIntervalSince1970, forKey: .date); try c.encode(bpm, forKey: .bpm)
    }
}
struct RunActiveWindow: Codable, Equatable {
    var start: Date
    var end: Date
    func contains(_ date: Date) -> Bool { date >= start && date < end }
    private enum CodingKeys: String, CodingKey { case start, end }
    init(start: Date, end: Date) { self.start = start; self.end = end }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        start = Date(timeIntervalSince1970: try c.decode(Double.self, forKey: .start))
        end = Date(timeIntervalSince1970: try c.decode(Double.self, forKey: .end))
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(start.timeIntervalSince1970, forKey: .start); try c.encode(end.timeIntervalSince1970, forKey: .end)
    }
}
struct HeartRateBatch: Codable, Identifiable {
    var version = 1
    var type = "coach.heart-rate-series"
    var id = UUID()
    var runID: UUID
    var sessionID: UUID
    var samples: [RunHeartRateSample]
    var final = false
    var valid: Bool {
        version == 1 && type == "coach.heart-rate-series" && samples.count <= 100 && samples.allSatisfy(\.valid)
    }
}
enum HeartRateSeries {
    static func merge(_ existing: [RunHeartRateSample], _ incoming: [RunHeartRateSample], windows: [RunActiveWindow]) -> [RunHeartRateSample] {
        var ids = Set<UUID>(), dates = Set<Date>()
        return (existing + incoming).filter { sample in
            guard sample.valid, windows.contains(where: { $0.contains(sample.date) }),
                  !ids.contains(sample.id), !dates.contains(sample.date) else { return false }
            ids.insert(sample.id); dates.insert(sample.date); return true
        }.sorted { $0.date < $1.date }.prefix(20000).map { $0 }
    }
    static func metrics(_ samples: [RunHeartRateSample]) -> (average: Double?, maximum: Double?) {
        let values = samples.filter(\.valid).map(\.bpm)
        guard !values.isEmpty else { return (nil, nil) }
        return (values.reduce(0, +) / Double(values.count), values.max())
    }
}
