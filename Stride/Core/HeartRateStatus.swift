import Foundation

enum HeartRateStatus: String, Codable {
    case recorded, permission_missing, no_samples, not_recorded
    var explanation: String {
        switch self {
        case .recorded: return "Heart rate recorded."
        case .permission_missing: return "Heart rate unavailable: a required Health permission was explicitly denied."
        case .no_samples: return "No usable Watch heart-rate measurements reached this run yet. Health read permission cannot be verified."
        case .not_recorded: return "Heart rate was not recorded with a diagnostic reason for this older run."
        }
    }
}
extension RunRecord {
    var resolvedHeartRateStatus: HeartRateStatus {
        let values = [heartRateAverageBPM, heartRateMaxBPM].compactMap { $0 }
        if values.contains(where: { $0.isFinite && (20...300).contains($0) }) { return .recorded }
        // Never claim recorded without an actual usable measurement.
        if heartRateStatus == .recorded { return .no_samples }
        return heartRateStatus ?? .not_recorded
    }
}

extension RunRecord {
    mutating func applyHeartRate(_ batch: HeartRateBatch) {
        guard batch.valid, batch.runID == id, batch.sessionID == sessionID,
              let windows = heartRateActiveWindows else { return }
        heartRateSamples = HeartRateSeries.merge(heartRateSamples ?? [], batch.samples, windows: windows)
        heartRateCaptureEnded = (heartRateCaptureEnded ?? false) || batch.final
        let metrics = HeartRateSeries.metrics(heartRateSamples ?? [])
        heartRateAverageBPM = metrics.average; heartRateMaxBPM = metrics.maximum
        heartRateStatus = metrics.average == nil ? .no_samples : .recorded
        if healthSaved, (heartRateSamples?.count ?? 0) > (healthHeartRateSampleCount ?? 0) {
            heartRateHealthNote = "The app has \(heartRateSamples?.count ?? 0) Watch measurements; the Health copy included \(healthHeartRateSampleCount ?? 0) at Save. Later deliveries are not added retrospectively to Health."
        }
    }
}
