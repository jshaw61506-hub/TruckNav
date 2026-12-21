import Foundation

/// Where a restriction value came from. Shown to the driver next to every value.
public enum DataSource: String, Codable, Sendable, CaseIterable {
    case osm = "OpenStreetMap"
    case osmPhysical = "OpenStreetMap (measured)"
    case nbi = "National Bridge Inventory"
    case fra = "FRA rail crossing inventory"
    case mdot = "MDOT"
    case driver = "Your report"
}

/// One source's opinion about one limit on one road segment.
public struct SourceReading<Value: Comparable & Sendable>: Sendable {
    public var source: DataSource
    public var observedOn: Date?
    public var limit: ParsedLimit<Value>
    /// True when the driver checked the posted sign in person. A verification
    /// settles "unknown" reports, but never raises a lower known value.
    public var isDriverVerification: Bool

    public init(source: DataSource, observedOn: Date? = nil, limit: ParsedLimit<Value>, isDriverVerification: Bool = false) {
        self.source = source
        self.observedOn = observedOn
        self.limit = limit
        self.isDriverVerification = isDriverVerification
    }
}

/// The merged limit for a road segment.
public enum Limit<Value: Comparable & Sendable>: Sendable {
    /// No source reports any restriction here (e.g. no structure overhead).
    case none
    /// The lowest credible value, and which source reported it.
    case known(Value, source: DataSource)
    /// A restriction exists but its value isn't trustworthy. `lowestKnown` is
    /// the lowest readable value, if any source had one, for display only.
    case unknown(lowestKnown: Value?, reasons: [String])

    public var isUnknown: Bool {
        if case .unknown = self { return true }
        return false
    }
}

extension Limit: Equatable where Value: Equatable {}

/// Combines observations from every source. The most restrictive value wins,
/// and any unreadable report makes the result unknown unless the driver has
/// verified the sign.
public enum RestrictionMerge {
    public static func merge<V: Comparable & Sendable>(_ observations: [SourceReading<V>]) -> Limit<V> {
        guard !observations.isEmpty else { return .none }

        var lowest: (value: V, source: DataSource)?
        var unknownReasons: [String] = []
        let verifiedByDriver = observations.contains { $0.isDriverVerification }

        for obs in observations {
            switch obs.limit {
            case .value(let v):
                if lowest == nil || v < lowest!.value { lowest = (v, obs.source) }
            case .unknown(let reason):
                unknownReasons.append("\(obs.source.rawValue): \(reason)")
            }
        }

        if !unknownReasons.isEmpty && !verifiedByDriver {
            return .unknown(lowestKnown: lowest?.value, reasons: unknownReasons)
        }
        if let lowest { return .known(lowest.value, source: lowest.source) }
        return .unknown(lowestKnown: nil, reasons: unknownReasons)
    }
}

/// OSM `hgv=*` access for heavy goods vehicles.
public enum TruckAccess: String, Codable, Sendable {
    case designated, yes, unspecified, destination, delivery, local, no

    /// Reads an OSM `hgv` value. Values that require permission are treated
    /// as `no`; values we don't recognise are `unspecified`.
    public init(osm raw: String?) {
        switch raw?.trimmingCharacters(in: .whitespaces).lowercased() {
        case "designated": self = .designated
        case "yes", "permissive": self = .yes
        case "destination": self = .destination
        case "delivery": self = .delivery
        case "local": self = .local
        case "no", "private", "permit", "agricultural", "forestry": self = .no
        default: self = .unspecified
        }
    }

    /// Trucks may use the road only to reach or leave a stop on it.
    public var isLocalAccessOnly: Bool { self == .destination || self == .delivery || self == .local }
}

public enum RoadClass: String, Codable, Sendable {
    case motorway, trunk, primary, secondary, tertiary, unclassified
    case residential, livingStreet, service, track, unknown

    /// Streets a truck should only use to reach a stop.
    public var isNeighborhoodStreet: Bool {
        self == .residential || self == .livingStreet || self == .service
    }
}

/// Everything known about one road segment, after merging all sources.
public struct RoadRestrictions: Sendable {
    public var maxHeight: Limit<Length>
    public var maxWidth: Limit<Length>
    public var maxLength: Limit<Length>
    public var maxWeight: Limit<Mass>
    public var maxAxleLoad: Limit<Mass>
    public var truckAccess: TruckAccess
    public var hazmatForbidden: Bool
    /// Road falls under seasonal weight restrictions ("frost laws").
    public var isSeasonalWeightRoad: Bool
    public var blockedByDriver: Bool
    public var roadClass: RoadClass

    public init(
        maxHeight: Limit<Length> = .none,
        maxWidth: Limit<Length> = .none,
        maxLength: Limit<Length> = .none,
        maxWeight: Limit<Mass> = .none,
        maxAxleLoad: Limit<Mass> = .none,
        truckAccess: TruckAccess = .unspecified,
        hazmatForbidden: Bool = false,
        isSeasonalWeightRoad: Bool = false,
        blockedByDriver: Bool = false,
        roadClass: RoadClass = .unknown
    ) {
        self.maxHeight = maxHeight
        self.maxWidth = maxWidth
        self.maxLength = maxLength
        self.maxWeight = maxWeight
        self.maxAxleLoad = maxAxleLoad
        self.truckAccess = truckAccess
        self.hazmatForbidden = hazmatForbidden
        self.isSeasonalWeightRoad = isSeasonalWeightRoad
        self.blockedByDriver = blockedByDriver
        self.roadClass = roadClass
    }
}
