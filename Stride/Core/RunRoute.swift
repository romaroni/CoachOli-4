import Foundation

struct GPSRoutePoint: Codable, Equatable {
    var latitude: Double
    var longitude: Double
    var timestamp: Date
    var horizontalAccuracy: Double

    var isValid: Bool {
        latitude.isFinite && longitude.isFinite && horizontalAccuracy.isFinite &&
        timestamp.timeIntervalSince1970.isFinite && (-90...90).contains(latitude) &&
        (-180...180).contains(longitude) && (0...30).contains(horizontalAccuracy)
    }
    func meters(to other: GPSRoutePoint) -> Double {
        let radians = Double.pi / 180
        let dLat = (other.latitude - latitude) * radians
        let dLon = (other.longitude - longitude) * radians
        let a = sin(dLat / 2) * sin(dLat / 2) + cos(latitude * radians) * cos(other.latitude * radians) * sin(dLon / 2) * sin(dLon / 2)
        return 6_371_000 * 2 * atan2(sqrt(max(0, min(1, a))), sqrt(max(0, 1 - a)))
    }
}

struct GPSRouteSegment: Codable, Identifiable, Equatable {
    var id: UUID
    var points: [GPSRoutePoint]
}

/// Shared by recorded distance and map geometry: pauses/gaps never form a bridge.
struct GPSRouteRecorder {
    private(set) var segments: [GPSRouteSegment] = []
    private(set) var truncated = false
    private var anchor: GPSRoutePoint?
    private var count = 0
    private let maxPoints: Int
    init(maxPoints: Int = 30000) { self.maxPoints = maxPoints }

    mutating func breakSegment() { anchor = nil }

    /// Returns accepted distance, or nil for rejected fixes. Never adds jump distance.
    mutating func append(_ point: GPSRoutePoint, now: Date) -> Double? {
        guard point.isValid, abs(point.timestamp.timeIntervalSince(now)) <= 10 else { return nil }
        var delta = 0.0
        var newSegment = anchor == nil
        if let previous = anchor {
            let seconds = point.timestamp.timeIntervalSince(previous.timestamp)
            guard seconds > 0 else { return nil }
            if seconds > 20 { newSegment = true }
            else {
                guard seconds >= 2 else { return nil }
                delta = previous.meters(to: point)
                guard delta / seconds <= 12 else { return nil }
                // Reduce stationary jitter while still retaining a position heartbeat.
                if delta < 3, seconds < 5 { return nil }
            }
        }
        anchor = point
        if count < maxPoints {
            if newSegment { segments.append(GPSRouteSegment(id: UUID(), points: [point])) }
            else if !segments.isEmpty { segments[segments.count - 1].points.append(point) }
            count += 1
        } else { truncated = true }
        return newSegment ? 0 : delta
    }
}

enum GPXRouteExport {
    static func document(title: String, segments: [GPSRouteSegment]) -> String {
        func escape(_ text: String) -> String {
            text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
                .replacingOccurrences(of: "'", with: "&apos;")
        }
        let body = segments.map { segment in
            let points = segment.points.filter(\.isValid).map { point in
                "<trkpt lat=\"\(point.latitude)\" lon=\"\(point.longitude)\"><time>\(point.timestamp.ISO8601Format())</time></trkpt>"
            }.joined(separator: "\n")
            return "<trkseg>\n\(points)\n</trkseg>"
        }.joined(separator: "\n")
        return "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<gpx version=\"1.1\" creator=\"Coach Oli\" xmlns=\"http://www.topografix.com/GPX/1/1\"><trk><name>\(escape(title))</name>\n\(body)\n</trk></gpx>"
    }
}
