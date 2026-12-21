import Foundation

public enum WeatherSeverity: Int, Codable, Sendable, CaseIterable {
    case minor, moderate, severe
}

/// Measurements of one candidate route. Everything is converted into
/// "equivalent seconds" by `SoftCostWeights`.
public struct RouteMetrics: Sendable {
    public var durationSeconds: Double
    public var trafficDelaySeconds: Double = 0
    /// Extra time lost on climbs (from the grade model).
    public var climbExtraSeconds: Double = 0
    /// Distance on long, steep downhill stretches.
    public var steepDescentMeters: Double = 0
    /// Distance inside active weather alerts, by severity.
    public var weatherAlertMeters: [WeatherSeverity: Double] = [:]
    /// Distance where forecast gusts pass the wind warning threshold.
    public var highWindMeters: Double = 0
    public var unprotectedLeftTurns: Int = 0
    public var tightTurns: Int = 0
    /// Distance on residential / living-street / service roads.
    public var neighborhoodMeters: Double = 0
    public var tollMeters: Double = 0
    public var ferryCount: Int = 0
    public var unpavedMeters: Double = 0

    public init(durationSeconds: Double) { self.durationSeconds = durationSeconds }
}

public struct AvoidOptions: Codable, Hashable, Sendable {
    public var tolls: Bool
    public var ferries: Bool
    public var unpaved: Bool

    public init(tolls: Bool = false, ferries: Bool = true, unpaved: Bool = true) {
        self.tolls = tolls
        self.ferries = ferries
        self.unpaved = unpaved
    }
}

/// How much each factor costs, in seconds. Editable defaults.
public struct SoftCostWeights: Codable, Hashable, Sendable {
    public var perUnprotectedLeftTurn: Double = 30
    public var perTightTurn: Double = 45
    public var perNeighborhoodKm: Double = 300
    public var perSteepDescentKm: Double = 120
    public var perWeatherKm: [WeatherSeverity: Double] = [.minor: 30, .moderate: 120, .severe: 600]
    public var perHighWindKmLoaded: Double = 60
    public var perHighWindKmEmpty: Double = 600
    public var perTollKm: Double = 15
    public var perAvoidedTollKm: Double = 600
    public var perAvoidedFerry: Double = 3600
    public var perUnpavedKm: Double = 120
    public var perAvoidedUnpavedKm: Double = 1800

    public init() {}

    public func score(_ m: RouteMetrics, avoid: AvoidOptions, trailerEmpty: Bool) -> Double {
        var total = m.durationSeconds + m.trafficDelaySeconds + m.climbExtraSeconds
        total += Double(m.unprotectedLeftTurns) * perUnprotectedLeftTurn
        total += Double(m.tightTurns) * perTightTurn
        total += m.neighborhoodMeters / 1000 * perNeighborhoodKm
        total += m.steepDescentMeters / 1000 * perSteepDescentKm
        for (severity, meters) in m.weatherAlertMeters {
            total += meters / 1000 * (perWeatherKm[severity] ?? 0)
        }
        total += m.highWindMeters / 1000 * (trailerEmpty ? perHighWindKmEmpty : perHighWindKmLoaded)
        total += m.tollMeters / 1000 * (avoid.tolls ? perAvoidedTollKm : perTollKm)
        if avoid.ferries { total += Double(m.ferryCount) * perAvoidedFerry }
        total += m.unpavedMeters / 1000 * (avoid.unpaved ? perAvoidedUnpavedKm : perUnpavedKm)
        return total
    }
}

public struct RouteCandidate: Sendable {
    public var id: String
    public var metrics: RouteMetrics
    public var verdict: RouteVerdict

    public init(id: String, metrics: RouteMetrics, verdict: RouteVerdict) {
        self.id = id
        self.metrics = metrics
        self.verdict = verdict
    }
}

/// Ranks routes that already passed the Route Guard. Soft costs never
/// override a hard block: unusable routes are dropped before scoring.
public enum SoftCostScorer {
    public static func rank(
        _ candidates: [RouteCandidate],
        weights: SoftCostWeights = SoftCostWeights(),
        avoid: AvoidOptions = AvoidOptions(),
        trailerEmpty: Bool = false
    ) -> [RouteCandidate] {
        candidates
            .filter { $0.verdict.isUsable }
            .map { ($0, weights.score($0.metrics, avoid: avoid, trailerEmpty: trailerEmpty)) }
            .sorted { a, b in
                // Fully verified routes always beat routes needing confirmation.
                let aConfirm = a.0.verdict.requiresDriverConfirmation
                let bConfirm = b.0.verdict.requiresDriverConfirmation
                if aConfirm != bConfirm { return !aConfirm }
                return a.1 < b.1
            }
            .map(\.0)
    }
}
