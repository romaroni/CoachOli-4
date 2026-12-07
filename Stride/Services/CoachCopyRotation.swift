import Foundation

/// Stored separately from athlete history. Rendering or Watch refresh never consumes another variant.
@MainActor
enum CoachCopyRotation {
    static func headline(_ record: RunRecord, watch: Bool = false) -> String {
        let options = CoachCopy.finishOptions(title: record.title, completed: record.finished, distance: record.distanceMeters,
                                             elevation: record.elevationGainMeters, elapsed: record.elapsedSeconds, watch: watch)
        let channel = watch ? "watch" : "phone"
        let defaults = UserDefaults.standard
        let category: String
        if !record.distanceMeters.isFinite || record.distanceMeters <= 0 { category = "time" }
        else if !record.finished { category = "partial" }
        else if CoachCopy.bookLabel(in: record.title) != nil { category = "book" }
        else if !watch, let gain = record.elevationGainMeters, gain.isFinite, gain > 50 { category = "elevation" }
        else { category = "distance" }
        let bagKey = "coach.copy.bag.\(channel).\(category)"
        let cacheKey = "coach.copy.cache.\(channel)"
        let signature = record.id.uuidString + "|" + options.joined(separator: "|")
        var cache = defaults.dictionary(forKey: cacheKey) as? [String: String] ?? [:]
        if let value = cache[signature] { return value }
        var bag = defaults.data(forKey: bagKey).flatMap { try? JSONDecoder().decode(CopyShuffleBag.self, from: $0) } ?? CopyShuffleBag()
        let value = options[bag.next(count: options.count)]
        if let data = try? JSONEncoder().encode(bag) { defaults.set(data, forKey: bagKey) }
        if cache.count >= 100 { cache.removeAll() }
        cache[signature] = value; defaults.set(cache, forKey: cacheKey)
        return value
    }
}
