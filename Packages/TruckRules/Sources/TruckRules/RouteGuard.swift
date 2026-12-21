import Foundation

public struct Coordinate: Hashable, Codable, Sendable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// One road segment of a computed route, with its merged restrictions looked
/// up from the on-phone restriction database (not from the router).
public struct RouteSegment: Sendable {
    public var id: String
    public var name: String?
    public var lengthMeters: Double
    public var restrictions: RoadRestrictions
    public var location: Coordinate?

    public init(id: String, name: String? = nil, lengthMeters: Double, restrictions: RoadRestrictions, location: Coordinate? = nil) {
        self.id = id
        self.name = name
        self.lengthMeters = lengthMeters
        self.restrictions = restrictions
        self.location = location
    }
}

/// What to do with unverified (unknown) restrictions.
public enum UnverifiedPolicy: Sendable {
    /// First routing pass: unknowns are blocks.
    case block
    /// Second pass, only when no fully verified route exists: unknowns are
    /// allowed but the driver must confirm each one before guidance starts.
    case allowWithConfirmation
}

public struct RouteFinding: Equatable, Sendable {
    public var segmentIndex: Int
    public var segmentID: String
    public var violation: Violation
}

public struct RouteVerdict: Sendable {
    public var segmentCount: Int
    /// Problems that make the route unusable. The route must not be shown.
    public var blocking: [RouteFinding]
    /// Unverified spots the driver must confirm (only under `.allowWithConfirmation`).
    public var needsConfirmation: [RouteFinding]

    public var isUsable: Bool { segmentCount > 0 && blocking.isEmpty }
    public var requiresDriverConfirmation: Bool { !needsConfirmation.isEmpty }
}

/// The last line of defense. It runs after the router and checks every
/// segment of a route against the hard rules, independent of how the router
/// was configured. A route with any blocking finding is thrown away.
public enum RouteGuard {
    public static func check(
        _ route: [RouteSegment],
        truck: TruckProfile,
        conditions: TripConditions,
        unverified: UnverifiedPolicy
    ) -> RouteVerdict {
        let localAccess = localAccessIndices(route)
        var blocking: [RouteFinding] = []
        var confirm: [RouteFinding] = []

        for (index, segment) in route.enumerated() {
            let violations = HardBlockRules.violations(
                on: segment.restrictions,
                for: truck,
                conditions: conditions,
                localAccessAllowed: localAccess.contains(index)
            )
            for v in violations {
                let finding = RouteFinding(segmentIndex: index, segmentID: segment.id, violation: v)
                if v.isUnverified && unverified == .allowWithConfirmation {
                    confirm.append(finding)
                } else {
                    blocking.append(finding)
                }
            }
        }
        return RouteVerdict(segmentCount: route.count, blocking: blocking, needsConfirmation: confirm)
    }

    /// Local-access-only roads (`hgv=destination` etc.) are legal only for the
    /// unbroken stretch at the very start (leaving a stop) or very end
    /// (arriving at a stop) of the route.
    static func localAccessIndices(_ route: [RouteSegment]) -> Set<Int> {
        var result = Set<Int>()
        var i = 0
        while i < route.count, route[i].restrictions.truckAccess.isLocalAccessOnly {
            result.insert(i); i += 1
        }
        var j = route.count - 1
        while j >= 0, route[j].restrictions.truckAccess.isLocalAccessOnly {
            result.insert(j); j -= 1
        }
        return result
    }
}
