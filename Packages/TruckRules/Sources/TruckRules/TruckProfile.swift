import Foundation

/// One group of axles (a single axle, a tandem, a tridem).
public struct AxleGroup: Hashable, Codable, Sendable {
    public var name: String
    public var axleCount: Int
    public var weight: Mass

    public init(name: String, axleCount: Int, weight: Mass) {
        self.name = name
        self.axleCount = max(1, axleCount)
        self.weight = weight
    }

    /// Load carried by each axle in the group (what OSM `maxaxleload` limits).
    public var perAxleWeight: Mass { weight / Double(axleCount) }
}

/// The driver's truck. Every value is editable in Settings.
public struct TruckProfile: Hashable, Codable, Sendable {
    public var height: Length
    /// Extra room added on top of `height` for every clearance decision. Never negative.
    public var heightBuffer: Length {
        didSet { if heightBuffer.meters < 0 { heightBuffer = Length(meters: 0) } }
    }
    public var width: Length
    public var length: Length
    public var axleGroups: [AxleGroup]
    public var hazmat: Bool

    public init(
        height: Length,
        heightBuffer: Length,
        width: Length,
        length: Length,
        axleGroups: [AxleGroup],
        hazmat: Bool
    ) {
        self.height = height
        self.heightBuffer = heightBuffer.meters < 0 ? Length(meters: 0) : heightBuffer
        self.width = width
        self.length = length
        self.axleGroups = axleGroups
        self.hazmat = hazmat
    }

    /// The driver's rig: 13'6", +3" buffer, 8'6" wide, 72' overall,
    /// 5 axles at 12,000 / 34,000 / 34,000 lb (80,000 lb gross), hazmat off.
    public static let defaultSemi = TruckProfile(
        height: Length(feet: 13, inches: 6),
        heightBuffer: .inches(3),
        width: Length(feet: 8, inches: 6),
        length: Length(feet: 72),
        axleGroups: [
            AxleGroup(name: "Steer", axleCount: 1, weight: .pounds(12_000)),
            AxleGroup(name: "Drive tandem", axleCount: 2, weight: .pounds(34_000)),
            AxleGroup(name: "Trailer tandem", axleCount: 2, weight: .pounds(34_000)),
        ],
        hazmat: false
    )

    /// Height used for every clearance decision: truck height plus buffer.
    public var workingHeight: Length { height + heightBuffer }

    public var grossWeight: Mass {
        Mass(kilograms: axleGroups.reduce(0) { $0 + $1.weight.kilograms })
    }

    public var axleCount: Int { axleGroups.reduce(0) { $0 + $1.axleCount } }

    /// Heaviest load on any single axle.
    public var heaviestPerAxleWeight: Mass {
        axleGroups.map(\.perAxleWeight).max() ?? Mass(kilograms: 0)
    }
}
