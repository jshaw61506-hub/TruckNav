import Foundation
import Observation
import TruckRules

/// What the driver wants routes to avoid, on top of the hard truck limits.
struct AvoidOptions: Codable, Equatable {
    var tolls = false
    var ferries = true
    var unpaved = true
}

/// Everything the driver sets, saved on the phone between launches.
@Observable
final class AppSettings {
    /// Bump when the disclaimer text changes, so the driver sees it again.
    static let disclaimerVersion = 1

    var truck: TruckProfile { didSet { save() } }
    var avoid: AvoidOptions { didSet { save() } }
    /// Michigan seasonal weight restrictions ("frost laws"). There is no data
    /// feed for the dates, so the driver switches this on when they are announced.
    var frostLawsActive: Bool { didSet { save() } }
    var acceptedDisclaimerVersion: Int { didSet { save() } }

    var hasAcceptedDisclaimer: Bool { acceptedDisclaimerVersion >= Self.disclaimerVersion }

    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "settings.v1"

    private struct Stored: Codable {
        var truck: TruckProfile
        var avoid: AvoidOptions
        var frostLawsActive: Bool
        var acceptedDisclaimerVersion: Int
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Stored.self, from: $0) }
        truck = stored?.truck ?? .defaultSemi
        avoid = stored?.avoid ?? AvoidOptions()
        frostLawsActive = stored?.frostLawsActive ?? false
        acceptedDisclaimerVersion = stored?.acceptedDisclaimerVersion ?? 0
    }

    func resetTruckToDefault() { truck = .defaultSemi }

    private func save() {
        let stored = Stored(truck: truck, avoid: avoid, frostLawsActive: frostLawsActive,
                            acceptedDisclaimerVersion: acceptedDisclaimerVersion)
        if let data = try? JSONEncoder().encode(stored) { defaults.set(data, forKey: Self.key) }
    }
}
