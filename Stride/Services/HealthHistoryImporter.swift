import Foundation
import HealthKit
import Combine

@MainActor
final class HealthHistoryImporter: ObservableObject {
    @Published private(set) var preview: [HealthWorkoutRecord] = []
    @Published private(set) var working = false
    @Published private(set) var status = ""
    private let health = HKHealthStore()
    private var workouts: [UUID: HKWorkout] = [:]

    func load(since: Date) async throws {
        guard !working else { return }
        working = true; defer { working = false }
        preview = []; workouts = [:]; status = "Reading Apple Health workouts…"
        guard HKHealthStore.isHealthDataAvailable() else { throw PlanError.invalid("HealthKit is unavailable on this device.") }
        let workout = HKObjectType.workoutType()
        let heart = HKQuantityType.quantityType(forIdentifier: .heartRate)!
        let distance = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning)!
        // Read-only recovery. No write permissions, medical records, routes or background sync.
        try await health.requestAuthorization(toShare: [], read: [workout, heart, distance])
        try Task.checkCancellation()
        let dates = HKQuery.predicateForSamples(withStart: Calendar.current.startOfDay(for: since), end: Date(), options: .strictStartDate)
        let types = NSCompoundPredicate(orPredicateWithSubpredicates: [HKQuery.predicateForWorkouts(with: .running), HKQuery.predicateForWorkouts(with: .walking)])
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [dates, types])
        let results: [HKWorkout] = try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: workout, predicate: predicate, limit: 10000,
                                      sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, samples, error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume(returning: (samples as? [HKWorkout]) ?? []) }
            }
            health.execute(query)
        }
        try Task.checkCancellation()
        workouts = Dictionary(uniqueKeysWithValues: results.map { ($0.uuid, $0) })
        let currentBundle = Bundle.main.bundleIdentifier ?? ""
        preview = results.map { workout in
            let source = workout.sourceRevision.source
            return HealthWorkoutRecord(id: workout.uuid, startedAt: workout.startDate, endedAt: workout.endDate,
                durationSeconds: workout.duration, distanceMeters: workout.totalDistance?.doubleValue(for: .meter()),
                activity: workout.workoutActivityType == .walking ? .walking : .running,
                sourceName: source.name, sourceBundleIdentifier: source.bundleIdentifier,
                recoveredCoachOli: HealthHistoryRules.isCoachOli(name: source.name, bundle: source.bundleIdentifier, currentBundle: currentBundle),
                userEntered: workout.metadata?[HKMetadataKeyWasUserEntered] as? Bool)
        }.filter(\.valid)
        status = preview.isEmpty ? "No readable workouts in this date range. Health read permission is private; an empty result cannot confirm whether access was granted." : "\(preview.count) workouts available for review. Up to 10,000 are loaded; adjust the date range if needed."
    }
    func prepareImport(_ records: [HealthWorkoutRecord]) async throws -> [HealthWorkoutRecord] {
        guard !working else { throw PlanError.invalid("Wait for the current Health request to finish.") }
        working = true; defer { working = false }
        var enriched: [HealthWorkoutRecord] = []
        // Bound concurrent queries instead of starting thousands of HealthKit queries together.
        for index in stride(from: 0, to: records.count, by: 4) {
            try Task.checkCancellation()
            status = "Reading workout heart rate: \(index) of \(records.count)…"
            let chunk = Array(records.dropFirst(index).prefix(4))
            let values = await withTaskGroup(of: HealthWorkoutRecord.self, returning: [HealthWorkoutRecord].self) { group in
                for record in chunk { group.addTask { @MainActor [self] in await enrich(record) } }
                var values: [HealthWorkoutRecord] = []
                for await record in group { values.append(record) }
                return values
            }
            enriched += values
        }
        try Task.checkCancellation()
        return enriched
    }
    private func enrich(_ record: HealthWorkoutRecord) async -> HealthWorkoutRecord {
        var record = record
        guard let workout = workouts[record.id] else { return record }
        let statistics: (Double?, Double?, String?) = await withCheckedContinuation { continuation in
            let type = HKQuantityType.quantityType(forIdentifier: .heartRate)!
            // Only samples associated with this exact workout; never ambient measurements in the same time range.
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: HKQuery.predicateForObjects(from: workout), options: [.discreteAverage, .discreteMax]) { _, result, error in
                let unit = HKUnit.count().unitDivided(by: .minute())
                continuation.resume(returning: (result?.averageQuantity()?.doubleValue(for: unit), result?.maximumQuantity()?.doubleValue(for: unit), error?.localizedDescription))
            }
            health.execute(query)
        }
        record.heartRateAverageBPM = statistics.0.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        record.heartRateMaxBPM = statistics.1.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        if let error = statistics.2 { record.heartRateNote = "Heart rate could not be read: " + error }
        else if record.heartRateAverageBPM == nil && record.heartRateMaxBPM == nil {
            record.heartRateNote = "No linked heart-rate data was readable for this workout. It may be absent or inaccessible; Health read permission is private."
        } else { record.heartRateNote = "Apple Health statistics for this exact workout; Health may weight measurements differently from Coach Oli’s live sample mean." }
        return record
    }
}

extension AppStore {
    @discardableResult
    func importHealthHistory(_ records: [HealthWorkoutRecord]) -> Bool {
        var count = 0
        let saved = update { data in
            let additions = HealthHistoryRules.newRecords(records, health: data.healthWorkouts ?? [], native: data.history)
            count = additions.count
            data.healthWorkouts = (data.healthWorkouts ?? []) + additions
        }
        if saved { notice = "Imported \(count) Apple Health workouts" }
        return saved
    }
}
