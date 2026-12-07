import Foundation
import HealthKit

@MainActor
final class WorkoutService: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var collecting = false
    private var failure: String?
    private var finalHeartRateAverage: Double?
    private var finalHeartRateMax: Double?
    private var stopDate: Date?
    var onFailure: ((String) -> Void)?
    private(set) var savedWorkoutID: UUID?
    private(set) var healthHeartRateSampleCount = 0
    private(set) var heartRateHealthNote = "No Health comparison yet."

    /// HealthKit does not expose read authorization status. Request completion is NOT proof of access.
    func requestHealthAccess() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw PlanError.invalid("HealthKit is unavailable on this device.") }
        let heartRate = HKQuantityType.quantityType(forIdentifier: .heartRate)!
        try await store.requestAuthorization(toShare: [HKObjectType.workoutType(), heartRate], read: [heartRate])
    }
    var heartRateStatus: HeartRateStatus {
        heartRateAverageBPM != nil || heartRateMaxBPM != nil ? .recorded : .no_samples
    }
    var heartRateDiagnostic: String {
        UserDefaults.standard.string(forKey: "coach.health.lastDiagnostic") ?? "No workout diagnostic captured yet."
    }
    private func logHeartRate(stage: String, savedWorkoutID: UUID? = nil, visibleSample: Bool? = nil) {
        let visible = visibleSample.map { $0 ? "yes" : "none visible (read permission unknown)" } ?? (savedWorkoutID == nil ? "not queried" : "query unavailable")
        let line = "\(Date().ISO8601Format()) · \(stage) · phone builder HR: \(heartRateStatus.rawValue) · saved workout: \(savedWorkoutID?.uuidString ?? "not saved") · linked HR visible: \(visible). Timestamped Watch measurements transfer to iPhone; Health contains only measurements available at Save."
        // Private, bounded diagnostic. Contains summary comparisons, never the raw series or locations.
        UserDefaults.standard.set(line, forKey: "coach.health.lastDiagnostic")
    }
    private func hasVisibleHeartRate(in workout: HKWorkout) async -> Bool? {
        await withCheckedContinuation { continuation in
            let type = HKQuantityType.quantityType(forIdentifier: .heartRate)!
            let query = HKSampleQuery(sampleType: type, predicate: HKQuery.predicateForObjects(from: workout), limit: 1, sortDescriptors: nil) { _, samples, error in
                continuation.resume(returning: error == nil ? !(samples ?? []).isEmpty : nil)
            }
            store.execute(query)
        }
    }
    func start(environment: RunEnvironment) async throws {
        failure = nil; stopDate = nil; finalHeartRateAverage = nil; finalHeartRateMax = nil
        savedWorkoutID = nil
        healthHeartRateSampleCount = 0; heartRateHealthNote = "No Health comparison yet."
        guard HKHealthStore.isHealthDataAvailable() else { throw PlanError.invalid("HealthKit is unavailable on this device.") }
        let workout = HKObjectType.workoutType()
        try await requestHealthAccess()
        guard store.authorizationStatus(for: workout) == .sharingAuthorized else {
            throw PlanError.invalid("Allow workout access in Settings → Health → Data Access & Devices → Coach Oli.")
        }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .running
        configuration.locationType = environment == .outdoor ? .outdoor : .indoor
        let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
        self.session = session; session.delegate = self
        let builder = session.associatedWorkoutBuilder()
        self.builder = builder; builder.delegate = self
        let source = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
        // The transferred Watch series is authoritative; do not mix in ambient/unrelated phone HR.
        source.disableCollection(for: HKQuantityType.quantityType(forIdentifier: .heartRate)!)
        builder.dataSource = source
        session.prepare()
        let date = Date(); session.startActivity(with: date)
        do {
            try await builder.beginCollection(at: date); collecting = true
            if let failure { throw PlanError.invalid(failure) }
        }
        catch { session.end(); builder.discardWorkout(); self.session = nil; self.builder = nil; throw error }
    }

    var heartRateAverageBPM: Double? {
        builder?.statistics(for: HKQuantityType.quantityType(forIdentifier: .heartRate)!)?
            .averageQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute())) ?? finalHeartRateAverage
    }
    var heartRateMaxBPM: Double? {
        builder?.statistics(for: HKQuantityType.quantityType(forIdentifier: .heartRate)!)?
            .maximumQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute())) ?? finalHeartRateMax
    }

    func pause() { session?.pause() }
    func resume() { session?.resume() }

    /// Stop immediately, then save/discard while the summary is visible.
    func stopActivity() { stopDate = Date(); session?.stopActivity(with: stopDate); logHeartRate(stage: "activity stopped") }
    func finish(save: Bool, heartRateSamples: [RunHeartRateSample] = []) async throws {
        guard let session else { return }
        let builder = self.builder
        defer { session.end(); self.session = nil; self.builder = nil; collecting = false }
        guard let builder else { return }
        do {
            if save, !heartRateSamples.isEmpty {
                let type = HKQuantityType.quantityType(forIdentifier: .heartRate)!
                if store.authorizationStatus(for: type) == .sharingAuthorized {
                    let samples = heartRateSamples.filter(\.valid).map { item in
                        HKQuantitySample(type: type, quantity: HKQuantity(unit: .count().unitDivided(by: .minute()), doubleValue: item.bpm),
                                         start: item.date, end: item.date, metadata: [HKMetadataKeyExternalUUID: item.id.uuidString, "CoachOliSensor": "Apple Watch builder measurement"])
                    }
                    do {
                        try await addHeartRateSamples(samples, to: builder)
                        healthHeartRateSampleCount = samples.count
                    }
                    catch { heartRateHealthNote = "Run HR is stored in the app; adding samples to Health failed: \(error.localizedDescription)" }
                } else { heartRateHealthNote = "Run HR is stored in the app; Heart Rate write access to Health is not enabled." }
            } else { heartRateHealthNote = save ? "No Watch measurements had arrived at Save." : "Workout not saved to Health." }
            if collecting {
                for _ in 0..<40 {
                    if session.state == .stopped || session.state == .ended { break }
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                try await builder.endCollection(at: stopDate ?? Date()); collecting = false
            }
            finalHeartRateAverage = heartRateAverageBPM; finalHeartRateMax = heartRateMaxBPM
            if save {
                let saved: HKWorkout? = try await builder.finishWorkout()
                savedWorkoutID = saved?.uuid
                var visible: Bool? = nil
                if let saved { visible = await hasVisibleHeartRate(in: saved) }
                if let saved, healthHeartRateSampleCount > 0 {
                    heartRateHealthNote = await compareHeartRate(in: saved, measurements: heartRateSamples)
                }
                logHeartRate(stage: "Health save finished; " + heartRateHealthNote, savedWorkoutID: saved?.uuid, visibleSample: visible)
            } else {
                builder.discardWorkout(); logHeartRate(stage: "local save; Health workout discarded")
            }
        } catch { builder.discardWorkout(); throw error }
    }

    /// This HealthKit overload requires a completion handler in the target SDK.
    /// Bridge it explicitly rather than relying on an unavailable async import.
    private func addHeartRateSamples(_ samples: [HKQuantitySample], to builder: HKLiveWorkoutBuilder) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            builder.add(samples) { success, error in
                if let error { continuation.resume(throwing: error) }
                else if success { continuation.resume(returning: ()) }
                else { continuation.resume(throwing: PlanError.invalid("HealthKit did not accept the heart-rate samples.")) }
            }
        }
    }

    private func compareHeartRate(in workout: HKWorkout, measurements: [RunHeartRateSample]) async -> String {
        let expected = HeartRateSeries.metrics(measurements)
        let observed: (Double?, Double?) = await withCheckedContinuation { continuation in
            let type = HKQuantityType.quantityType(forIdentifier: .heartRate)!
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: HKQuery.predicateForObjects(from: workout), options: [.discreteAverage, .discreteMax]) { _, result, _ in
                let unit = HKUnit.count().unitDivided(by: .minute())
                continuation.resume(returning: (result?.averageQuantity()?.doubleValue(for: unit), result?.maximumQuantity()?.doubleValue(for: unit)))
            }
            store.execute(query)
        }
        guard let average = observed.0, let maximum = observed.1, let expectedAverage = expected.average, let expectedMaximum = expected.maximum else {
            return "Added \(healthHeartRateSampleCount) Watch measurements to this Health workout; its HR statistics were not readable for comparison. Read authorization is private."
        }
        let matches = abs(average - expectedAverage) <= 1 && abs(maximum - expectedMaximum) <= 1
        return "\(matches ? "Matched within 1 bpm" : "Health aggregation differs"): Health average \(String(format: "%.2f", average)), max \(String(format: "%.2f", maximum)); app arithmetic sample mean \(String(format: "%.2f", expectedAverage)), max \(String(format: "%.2f", expectedMaximum)); \(healthHeartRateSampleCount) timestamped measurements. Health may weight samples differently."
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {}
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        let text = error.localizedDescription
        Task { @MainActor in
            guard self.session === workoutSession else { return }
            self.failure = text; self.onFailure?(text)
        }
    }
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {}
}
