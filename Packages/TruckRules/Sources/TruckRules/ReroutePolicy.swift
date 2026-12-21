import Foundation

public enum ManeuverKind: String, Codable, Sendable {
    case depart, straight, slightLeft, left, sharpLeft, slightRight, right, sharpRight
    case uTurn, ramp, merge, roundabout, arrive
}

public struct RouteManeuver: Sendable {
    public var kind: ManeuverKind
    public var distanceFromStartMeters: Double
    /// The maneuver happens at a freeway interchange or a mapped truck
    /// turnaround (truck stop, rest area), where turning around is legal and safe.
    public var isAtInterchangeOrTurnaround: Bool

    public init(kind: ManeuverKind, distanceFromStartMeters: Double, isAtInterchangeOrTurnaround: Bool = false) {
        self.kind = kind
        self.distanceFromStartMeters = distanceFromStartMeters
        self.isAtInterchangeOrTurnaround = isAtInterchangeOrTurnaround
    }
}

public struct RerouteOption: Sendable {
    public var segments: [RouteSegment]
    public var maneuvers: [RouteManeuver]
    public var verdict: RouteVerdict

    public init(segments: [RouteSegment], maneuvers: [RouteManeuver], verdict: RouteVerdict) {
        self.segments = segments
        self.maneuvers = maneuvers
        self.verdict = verdict
    }
}

public enum RerouteRejection: Equatable, Sendable {
    case failsRouteGuard
    case uTurnOffInterchange(atMeters: Double)
    case neighborhoodStreet(segmentID: String)
}

public enum RerouteDecision: Equatable, Sendable {
    /// Use this option (index into the options given).
    case use(index: Int)
    /// Nothing passed: keep the driver on the current road and try again shortly.
    case continueOnCurrentRoad
}

/// Rules a reroute must follow after a missed turn: never a U-turn on a
/// street, never a detour through neighborhood streets.
public enum ReroutePolicy {
    /// Neighborhood streets this close to the destination are treated as the
    /// final approach and allowed.
    public static let finalApproachMeters = 1_500.0

    public static func rejection(for option: RerouteOption) -> RerouteRejection? {
        guard option.verdict.isUsable else { return .failsRouteGuard }

        for m in option.maneuvers where m.kind == .uTurn && !m.isAtInterchangeOrTurnaround {
            return .uTurnOffInterchange(atMeters: m.distanceFromStartMeters)
        }

        let total = option.segments.reduce(0) { $0 + $1.lengthMeters }
        // If the truck is already on a neighborhood street (it took the wrong
        // turn into one), the stretch it is on now has to be allowed.
        var startRun = 0
        while startRun < option.segments.count, option.segments[startRun].restrictions.roadClass.isNeighborhoodStreet {
            startRun += 1
        }

        var distance = 0.0
        for (i, seg) in option.segments.enumerated() {
            let segStart = distance
            distance += seg.lengthMeters
            guard seg.restrictions.roadClass.isNeighborhoodStreet, i >= startRun else { continue }
            let inFinalApproach = total - segStart <= finalApproachMeters
            if !inFinalApproach { return .neighborhoodStreet(segmentID: seg.id) }
        }
        return nil
    }

    /// Picks the first acceptable option. Options should already be sorted
    /// best-first (see `SoftCostScorer`).
    public static func decide(_ options: [RerouteOption]) -> RerouteDecision {
        for (i, option) in options.enumerated() where rejection(for: option) == nil {
            return .use(index: i)
        }
        return .continueOnCurrentRoad
    }
}
