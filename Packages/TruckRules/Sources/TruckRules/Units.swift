import Foundation

/// A length stored in meters. All comparisons in TruckRules use this type so
/// feet/inches vs. meters can never be mixed up.
public struct Length: Comparable, Hashable, Codable, Sendable, CustomStringConvertible {
    public static let metersPerInch = 0.0254

    public let meters: Double

    public init(meters: Double) { self.meters = meters }

    public init(feet: Double, inches: Double = 0) {
        self.meters = (feet * 12 + inches) * Length.metersPerInch
    }

    public static func inches(_ value: Double) -> Length {
        Length(meters: value * metersPerInch)
    }

    public var totalInches: Double { meters / Length.metersPerInch }

    /// Rounded down to whole inches, so a displayed clearance is never
    /// higher than the real one.
    public var feetAndInchesRoundedDown: (feet: Int, inches: Int) {
        let total = Int((totalInches + 1e-6).rounded(.down))
        return (total / 12, total % 12)
    }

    /// e.g. 13'6"
    public var description: String {
        let parts = feetAndInchesRoundedDown
        return "\(parts.feet)'\(parts.inches)\""
    }

    public static func < (lhs: Length, rhs: Length) -> Bool { lhs.meters < rhs.meters }
    public static func + (lhs: Length, rhs: Length) -> Length { Length(meters: lhs.meters + rhs.meters) }
    public static func - (lhs: Length, rhs: Length) -> Length { Length(meters: lhs.meters - rhs.meters) }
}

/// A mass stored in kilograms.
public struct Mass: Comparable, Hashable, Codable, Sendable, CustomStringConvertible {
    public static let kilogramsPerPound = 0.45359237
    public static let kilogramsPerShortTon = 907.18474

    public let kilograms: Double

    public init(kilograms: Double) { self.kilograms = kilograms }

    public static func pounds(_ value: Double) -> Mass { Mass(kilograms: value * kilogramsPerPound) }
    public static func metricTons(_ value: Double) -> Mass { Mass(kilograms: value * 1000) }
    public static func shortTons(_ value: Double) -> Mass { Mass(kilograms: value * kilogramsPerShortTon) }

    public var pounds: Double { kilograms / Mass.kilogramsPerPound }
    public var metricTons: Double { kilograms / 1000 }

    public var description: String { "\(Int(pounds.rounded())) lb" }

    public static func < (lhs: Mass, rhs: Mass) -> Bool { lhs.kilograms < rhs.kilograms }
    public static func * (lhs: Mass, rhs: Double) -> Mass { Mass(kilograms: lhs.kilograms * rhs) }
    public static func / (lhs: Mass, rhs: Double) -> Mass { Mass(kilograms: lhs.kilograms / rhs) }
}

/// A speed stored in meters per second.
public struct Speed: Comparable, Hashable, Codable, Sendable {
    public static let metersPerSecondPerMph = 0.44704

    public let metersPerSecond: Double

    public init(metersPerSecond: Double) { self.metersPerSecond = metersPerSecond }

    public static func mph(_ value: Double) -> Speed { Speed(metersPerSecond: value * metersPerSecondPerMph) }
    public static func kmh(_ value: Double) -> Speed { Speed(metersPerSecond: value / 3.6) }

    public var mph: Double { metersPerSecond / Speed.metersPerSecondPerMph }

    public static func < (lhs: Speed, rhs: Speed) -> Bool { lhs.metersPerSecond < rhs.metersPerSecond }
}
