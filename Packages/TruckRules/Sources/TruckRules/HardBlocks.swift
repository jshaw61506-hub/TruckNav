import Foundation

/// How an overhead clearance compares with the truck. Drives the alert colors.
public enum ClearanceStatus: Equatable, Sendable {
    /// No structure overhead.
    case noStructure
    /// Clears the truck plus the full safety buffer. `spare` is room left over the working height.
    case clear(spare: Length)
    /// Clears the bare truck but not the buffer. Treated as a block for routing.
    case tight(overTruck: Length)
    /// Lower than the truck itself.
    case blocked(shortBy: Length)
    /// A structure exists but its height isn't verified.
    case unknown(lowestReported: Length?)

    public static func evaluate(_ clearance: Limit<Length>, for truck: TruckProfile) -> ClearanceStatus {
        switch clearance {
        case .none:
            return .noStructure
        case .unknown(let lowest, _):
            return .unknown(lowestReported: lowest)
        case .known(let c, _):
            // 1 micrometer tolerance so 13'9" vs. 13'6"+3" compares as equal
            // despite floating-point rounding. Far below any real measurement.
            let tolerance = 1e-6
            if c.meters + tolerance >= truck.workingHeight.meters { return .clear(spare: c - truck.workingHeight) }
            if c.meters + tolerance >= truck.height.meters { return .tight(overTruck: c - truck.height) }
            return .blocked(shortBy: truck.height - c)
        }
    }
}

/// Settings that apply to a whole trip.
public struct TripConditions: Sendable {
    /// Seasonal weight restrictions ("frost laws") in force.
    public var frostLawsActive: Bool
    /// Normal legal load per axle that the frost-law reduction is taken from.
    public var normalPerAxleLimit: Mass
    /// Fraction removed from the normal limit while frost laws apply (0.35 = 35%).
    public var frostLawReduction: Double

    public init(frostLawsActive: Bool = false,
                normalPerAxleLimit: Mass = .pounds(18_000),
                frostLawReduction: Double = 0.35) {
        self.frostLawsActive = frostLawsActive
        self.normalPerAxleLimit = normalPerAxleLimit
        self.frostLawReduction = min(max(frostLawReduction, 0), 1)
    }

    public var frostLawPerAxleLimit: Mass { normalPerAxleLimit * (1 - frostLawReduction) }
}

/// A reason a road segment can't be used.
public enum Violation: Equatable, Sendable {
    case tooTall(clearance: Length, workingHeight: Length)
    case clearanceUnknown(lowestReported: Length?)
    case tooHeavy(limit: Mass, gross: Mass)
    case axleTooHeavy(limit: Mass, heaviestAxle: Mass)
    case weightLimitUnknown
    case tooLong(limit: Length, truck: Length)
    case tooWide(limit: Length, truck: Length)
    case sizeLimitUnknown
    case noTrucks
    case trucksLocalAccessOnly
    case hazmatForbidden
    case frostLaw(limitPerAxle: Mass, heaviestAxle: Mass)
    case blockedByDriver

    /// Unverified data: blocked on the first routing pass, and allowed on the
    /// second pass only with a loud warning the driver must confirm.
    public var isUnverified: Bool {
        switch self {
        case .clearanceUnknown, .weightLimitUnknown, .sizeLimitUnknown: return true
        default: return false
        }
    }

    /// Short text for the screen and for voice.
    public var summary: String {
        switch self {
        case .tooTall(let c, let w): return "Low clearance \(c) (you need \(w))"
        case .clearanceUnknown: return "Clearance not verified"
        case .tooHeavy(let l, _): return "Weight limit \(l)"
        case .axleTooHeavy(let l, _): return "Axle limit \(l)"
        case .weightLimitUnknown: return "Weight limit not verified"
        case .tooLong(let l, _): return "Length limit \(l)"
        case .tooWide(let l, _): return "Width limit \(l)"
        case .sizeLimitUnknown: return "Size limit not verified"
        case .noTrucks: return "No trucks"
        case .trucksLocalAccessOnly: return "Trucks: local delivery only"
        case .hazmatForbidden: return "No hazmat"
        case .frostLaw(let l, _): return "Frost law: \(l) per axle"
        case .blockedByDriver: return "Blocked by you"
        }
    }
}

/// The hard rules. If any of these return a violation the segment is never
/// used (unverified ones only after driver confirmation).
public enum HardBlockRules {
    /// - Parameter localAccessAllowed: true when this segment is part of the
    ///   approach to (or exit from) a stop, so `hgv=destination` roads are legal.
    public static func violations(
        on road: RoadRestrictions,
        for truck: TruckProfile,
        conditions: TripConditions,
        localAccessAllowed: Bool
    ) -> [Violation] {
        var found: [Violation] = []

        switch ClearanceStatus.evaluate(road.maxHeight, for: truck) {
        case .noStructure, .clear: break
        case .tight, .blocked:
            if case .known(let c, _) = road.maxHeight {
                found.append(.tooTall(clearance: c, workingHeight: truck.workingHeight))
            }
        case .unknown(let lowest):
            found.append(.clearanceUnknown(lowestReported: lowest))
        }

        switch road.maxWeight {
        case .none: break
        case .known(let limit, _):
            if exceeds(truck.grossWeight, limit) { found.append(.tooHeavy(limit: limit, gross: truck.grossWeight)) }
        case .unknown: found.append(.weightLimitUnknown)
        }

        switch road.maxAxleLoad {
        case .none: break
        case .known(let limit, _):
            if exceeds(truck.heaviestPerAxleWeight, limit) {
                found.append(.axleTooHeavy(limit: limit, heaviestAxle: truck.heaviestPerAxleWeight))
            }
        case .unknown: found.append(.weightLimitUnknown)
        }

        switch road.maxLength {
        case .none: break
        case .known(let limit, _):
            if exceeds(truck.length, limit) { found.append(.tooLong(limit: limit, truck: truck.length)) }
        case .unknown: found.append(.sizeLimitUnknown)
        }

        switch road.maxWidth {
        case .none: break
        case .known(let limit, _):
            if exceeds(truck.width, limit) { found.append(.tooWide(limit: limit, truck: truck.width)) }
        case .unknown: found.append(.sizeLimitUnknown)
        }

        if road.truckAccess == .no { found.append(.noTrucks) }
        if road.truckAccess.isLocalAccessOnly && !localAccessAllowed { found.append(.trucksLocalAccessOnly) }
        if truck.hazmat && road.hazmatForbidden { found.append(.hazmatForbidden) }

        if conditions.frostLawsActive && road.isSeasonalWeightRoad {
            let limit = conditions.frostLawPerAxleLimit
            if exceeds(truck.heaviestPerAxleWeight, limit) {
                found.append(.frostLaw(limitPerAxle: limit, heaviestAxle: truck.heaviestPerAxleWeight))
            }
        }

        if road.blockedByDriver { found.append(.blockedByDriver) }
        return found
    }

    /// "Over the limit" with a rounding tolerance far below any real
    /// measurement, so equal values from different unit conversions never
    /// count as over.
    static func exceeds(_ value: Mass, _ limit: Mass) -> Bool {
        value.kilograms > limit.kilograms + 0.01
    }

    static func exceeds(_ value: Length, _ limit: Length) -> Bool {
        value.meters > limit.meters + 1e-6
    }
}
