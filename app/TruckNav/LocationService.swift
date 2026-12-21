import CoreLocation
import Observation
import TruckRules

/// GPS position and speed, plus the "is the truck moving" state that locks
/// hands-on controls.
@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {
    /// Controls lock above this speed.
    static let lockSpeed = Speed.mph(5)
    /// ...and unlock only after the truck has been below `unlockSpeed` this long,
    /// so a rolling stop at a light doesn't flash the controls open.
    static let unlockSpeed = Speed.mph(3)
    static let unlockDelay: TimeInterval = 4

    private(set) var location: CLLocation?
    private(set) var authorization: CLAuthorizationStatus = .notDetermined
    /// Ground speed, or nil when the GPS can't measure it well enough to show.
    private(set) var speed: Speed?
    private(set) var isMoving = false

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var slowSince: Date?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .automotiveNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        authorization = manager.authorizationStatus
    }

    func start() {
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        manager.startUpdatingLocation()
        manager.startUpdatingHeading()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        if authorization == .authorizedWhenInUse || authorization == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let fix = locations.last, fix.horizontalAccuracy >= 0 else { return }
        location = fix
        speed = Self.displayableSpeed(of: fix)
        updateMoving(fix)
    }

    /// Speed is shown only when the GPS reports it with usable accuracy.
    static func displayableSpeed(of fix: CLLocation) -> Speed? {
        guard fix.speed >= 0, fix.speedAccuracy >= 0, fix.speedAccuracy <= 2.5 else { return nil }
        return Speed(metersPerSecond: fix.speed)
    }

    private func updateMoving(_ fix: CLLocation) {
        // A bad speed reading keeps the last state: never unlock on missing data.
        guard fix.speed >= 0 else { return }
        let current = Speed(metersPerSecond: fix.speed)
        if current > Self.lockSpeed {
            isMoving = true
            slowSince = nil
        } else if isMoving, current < Self.unlockSpeed {
            let since = slowSince ?? fix.timestamp
            slowSince = since
            if fix.timestamp.timeIntervalSince(since) >= Self.unlockDelay { isMoving = false }
        } else {
            slowSince = nil
        }
    }
}
