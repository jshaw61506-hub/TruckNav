import XCTest
@testable import TruckRules

final class RouteGuardTests: XCTestCase {
    let truck = TruckProfile.defaultSemi

    private func seg(_ id: String, _ r: RoadRestrictions = RoadRestrictions(), meters: Double = 500) -> RouteSegment {
        RouteSegment(id: id, lengthMeters: meters, restrictions: r)
    }

    private func lowBridge(_ feet: Double, _ inches: Double) -> RoadRestrictions {
        RoadRestrictions(maxHeight: .known(Length(feet: feet, inches: inches), source: .nbi))
    }

    private func check(_ route: [RouteSegment], _ policy: UnverifiedPolicy = .block) -> RouteVerdict {
        RouteGuard.check(route, truck: truck, conditions: TripConditions(), unverified: policy)
    }

    func testCleanRouteIsUsable() {
        let v = check([seg("a"), seg("b", lowBridge(14, 2)), seg("c")])
        XCTAssertTrue(v.isUsable)
        XCTAssertFalse(v.requiresDriverConfirmation)
    }

    func testRouteThroughKnownLowBridgeIsRejectedEvenIfTheRouterReturnedIt() {
        let v = check([seg("a"), seg("low", lowBridge(12, 10)), seg("c")])
        XCTAssertFalse(v.isUsable)
        XCTAssertEqual(v.blocking.map(\.segmentID), ["low"])
    }

    func testLowBridgeStillBlocksOnTheConfirmationPass() {
        // Only *unverified* data can be confirmed by the driver. A known low
        // bridge is never negotiable.
        let v = check([seg("low", lowBridge(13, 0))], .allowWithConfirmation)
        XCTAssertFalse(v.isUsable)
    }

    func testUnknownClearanceBlocksOnFirstPassAndNeedsConfirmationOnSecond() {
        let unknown = RoadRestrictions(maxHeight: .unknown(lowestKnown: nil, reasons: ["no height listed"]))
        let route = [seg("a"), seg("u", unknown), seg("c")]
        XCTAssertFalse(check(route, .block).isUsable)
        let second = check(route, .allowWithConfirmation)
        XCTAssertTrue(second.isUsable)
        XCTAssertTrue(second.requiresDriverConfirmation)
        XCTAssertEqual(second.needsConfirmation.map(\.segmentID), ["u"])
    }

    func testEmptyRouteIsNeverUsable() {
        XCTAssertFalse(check([]).isUsable)
    }

    func testDestinationOnlyRoadsAllowedOnlyAtTheEnds() {
        let dest = RoadRestrictions(truckAccess: .destination)
        XCTAssertTrue(check([seg("start", dest), seg("mid"), seg("end", dest)]).isUsable)
        let cutThrough = check([seg("a"), seg("shortcut", dest), seg("b")])
        XCTAssertFalse(cutThrough.isUsable, "a destination-only road used as a shortcut")
        XCTAssertEqual(cutThrough.blocking.map(\.segmentID), ["shortcut"])
    }

    func testEverySegmentIsChecked() {
        let route = (0..<200).map { seg("s\($0)") } + [seg("last", lowBridge(11, 0))]
        let v = check(route)
        XCTAssertEqual(v.blocking.first?.segmentIndex, 200)
    }
}
