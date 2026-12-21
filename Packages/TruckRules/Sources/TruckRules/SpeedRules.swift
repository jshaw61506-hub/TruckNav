import Foundation

/// Truck speed limits.
public enum SpeedRules {
    /// Michigan (MCL 257.627, as amended by 2023 PA 212): trucks of 10,000 lb
    /// or more may not exceed 65 mph where the posted limit is higher.
    public static let michiganTruckCap = Speed.mph(65)
    public static let michiganTruckCapWeight = Mass.pounds(10_000)
    /// Michigan: 35 mph on roads under seasonal weight restrictions (MCL 257.627(3)).
    public static let frostLawSpeed = Speed.mph(35)

    /// The lowest limit that applies to this truck, or nil if no limit is known.
    /// - Parameters:
    ///   - posted: OSM `maxspeed`.
    ///   - postedTruck: OSM `maxspeed:hgv`, if tagged.
    ///   - stateCode: two-letter state, e.g. "MI".
    public static func truckLimit(
        posted: Speed?,
        postedTruck: Speed?,
        stateCode: String?,
        grossWeight: Mass,
        onSeasonalRoadWhileFrostLawsActive: Bool
    ) -> Speed? {
        var candidates = [posted, postedTruck].compactMap { $0 }
        if stateCode?.uppercased() == "MI", grossWeight >= michiganTruckCapWeight,
           let posted, posted > michiganTruckCap {
            candidates.append(michiganTruckCap)
        }
        if onSeasonalRoadWhileFrostLawsActive { candidates.append(frostLawSpeed) }
        return candidates.min()
    }

    /// True when the displayed (whole-mph) speed is above the displayed limit.
    /// Comparing rounded values keeps the speedometer from flickering red at
    /// exactly the limit.
    public static func isOver(_ speed: Speed, limit: Speed) -> Bool {
        speed.mph.rounded() > limit.mph.rounded()
    }
}
