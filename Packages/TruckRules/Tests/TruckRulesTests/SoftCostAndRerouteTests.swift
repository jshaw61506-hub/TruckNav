import XCTest
@testable import TruckRules

final class SoftCostAndRerouteTests: XCTestCase {
    let truck = TruckProfile.defaultSemi

    private func verdict(_ segments: [RouteSegment]) -> RouteVerdict {
        RouteGuard.check(segments, truck: truck, conditions: TripConditions(), unverified: .allowWithConfirmation)
    }

    private func seg(_ id: String, _ cls: RoadClass = .primary, meters: Double = 1_000,
                     height: Limit<Length> = .none) -> RouteSegment {
        RouteSegment(id: id, lengthMeters: meters, restrictions: RoadRestrictions(maxHeight: height, roadClass: cls))
    }

    // MARK: Soft costs

    func testSoftCostsNeverRescueABlockedRoute() {
        let fastButLow = RouteCandidate(id: "fast", metrics: RouteMetrics(durationSeconds: 600),
                                        verdict: verdict([seg("x", height: .known(Length(feet: 12), source: .nbi))]))
        let slowButSafe = RouteCandidate(id: "slow", metrics: RouteMetrics(durationSeconds: 3_000),
                                         verdict: verdict([seg("y")]))
        XCTAssertEqual(SoftCostScorer.rank([fastButLow, slowButSafe]).map(\.id), ["slow"])
    }

    func testVerifiedRouteBeatsFasterUnverifiedRoute() {
        let unknown: Limit<Length> = .unknown(lowestKnown: nil, reasons: ["no height"])
        let fastUnverified = RouteCandidate(id: "unverified", metrics: RouteMetrics(durationSeconds: 600),
                                            verdict: verdict([seg("u", height: unknown)]))
        let slowVerified = RouteCandidate(id: "verified", metrics: RouteMetrics(durationSeconds: 1_800),
                                          verdict: verdict([seg("v")]))
        XCTAssertEqual(SoftCostScorer.rank([fastUnverified, slowVerified]).map(\.id), ["verified", "unverified"])
    }

    func testNeighborhoodStreetsAndLeftTurnsCost() {
        var shortcut = RouteMetrics(durationSeconds: 1_000)
        shortcut.neighborhoodMeters = 2_000   // +600 s
        shortcut.unprotectedLeftTurns = 4     // +120 s
        let main = RouteMetrics(durationSeconds: 1_500)
        let ok = verdict([seg("a")])
        let ranked = SoftCostScorer.rank([
            RouteCandidate(id: "shortcut", metrics: shortcut, verdict: ok),
            RouteCandidate(id: "main", metrics: main, verdict: ok),
        ])
        XCTAssertEqual(ranked.map(\.id), ["main", "shortcut"])
    }

    func testHighWindMattersMoreWhenEmpty() {
        var windy = RouteMetrics(durationSeconds: 1_000)
        windy.highWindMeters = 10_000
        let w = SoftCostWeights()
        XCTAssertGreaterThan(w.score(windy, avoid: AvoidOptions(), trailerEmpty: true),
                             w.score(windy, avoid: AvoidOptions(), trailerEmpty: false))
    }

    func testAvoidTollsRaisesTollCost() {
        var toll = RouteMetrics(durationSeconds: 1_000)
        toll.tollMeters = 10_000
        let w = SoftCostWeights()
        XCTAssertGreaterThan(w.score(toll, avoid: AvoidOptions(tolls: true), trailerEmpty: false),
                             w.score(toll, avoid: AvoidOptions(tolls: false), trailerEmpty: false))
    }

    // MARK: Reroute policy

    func testRerouteRejectsUTurnOnAStreet() {
        let segs = [seg("a"), seg("b")]
        let option = RerouteOption(segments: segs,
                                   maneuvers: [RouteManeuver(kind: .uTurn, distanceFromStartMeters: 200)],
                                   verdict: verdict(segs))
        XCTAssertEqual(ReroutePolicy.rejection(for: option), .uTurnOffInterchange(atMeters: 200))
    }

    func testRerouteAllowsTurningAroundAtAnInterchange() {
        let segs = [seg("a", .motorway), seg("b", .motorway)]
        let option = RerouteOption(segments: segs,
                                   maneuvers: [RouteManeuver(kind: .uTurn, distanceFromStartMeters: 3_000,
                                                             isAtInterchangeOrTurnaround: true)],
                                   verdict: verdict(segs))
        XCTAssertNil(ReroutePolicy.rejection(for: option))
    }

    func testRerouteRejectsDetourThroughNeighborhood() {
        let segs = [seg("main"), seg("elm", .residential, meters: 400), seg("main2", meters: 5_000)]
        let option = RerouteOption(segments: segs, maneuvers: [], verdict: verdict(segs))
        XCTAssertEqual(ReroutePolicy.rejection(for: option), .neighborhoodStreet(segmentID: "elm"))
    }

    func testRerouteAllowsResidentialFinalApproach() {
        let segs = [seg("main", meters: 5_000), seg("customer st", .residential, meters: 300)]
        let option = RerouteOption(segments: segs, maneuvers: [], verdict: verdict(segs))
        XCTAssertNil(ReroutePolicy.rejection(for: option))
    }

    func testRerouteAllowsLeavingTheStreetTheTruckIsAlreadyOn() {
        // The driver turned onto a residential street by mistake; the way out is fine.
        let segs = [seg("wrong turn", .residential, meters: 200), seg("main", meters: 5_000)]
        let option = RerouteOption(segments: segs, maneuvers: [], verdict: verdict(segs))
        XCTAssertNil(ReroutePolicy.rejection(for: option))
    }

    func testRerouteRejectsAnythingFailingRouteGuard() {
        let segs = [seg("low", height: .known(Length(feet: 12), source: .nbi))]
        let option = RerouteOption(segments: segs, maneuvers: [], verdict: verdict(segs))
        XCTAssertEqual(ReroutePolicy.rejection(for: option), .failsRouteGuard)
    }

    func testWhenNothingPassesKeepDriving() {
        let segs = [seg("a")]
        let bad = RerouteOption(segments: segs, maneuvers: [RouteManeuver(kind: .uTurn, distanceFromStartMeters: 50)],
                                verdict: verdict(segs))
        XCTAssertEqual(ReroutePolicy.decide([bad]), .continueOnCurrentRoad)
        let good = RerouteOption(segments: segs, maneuvers: [], verdict: verdict(segs))
        XCTAssertEqual(ReroutePolicy.decide([bad, good]), .use(index: 1))
    }

    // MARK: Speed

    func testMichiganTruckSpeedCap() {
        let gross = truck.grossWeight
        XCTAssertEqual(SpeedRules.truckLimit(posted: .mph(75), postedTruck: nil, stateCode: "MI", grossWeight: gross,
                                             onSeasonalRoadWhileFrostLawsActive: false), .mph(65))
        XCTAssertEqual(SpeedRules.truckLimit(posted: .mph(55), postedTruck: nil, stateCode: "MI", grossWeight: gross,
                                             onSeasonalRoadWhileFrostLawsActive: false), .mph(55))
        XCTAssertEqual(SpeedRules.truckLimit(posted: .mph(75), postedTruck: nil, stateCode: "OH", grossWeight: gross,
                                             onSeasonalRoadWhileFrostLawsActive: false), .mph(75))
        XCTAssertEqual(SpeedRules.truckLimit(posted: .mph(70), postedTruck: .mph(60), stateCode: "IN", grossWeight: gross,
                                             onSeasonalRoadWhileFrostLawsActive: false), .mph(60))
        XCTAssertEqual(SpeedRules.truckLimit(posted: .mph(55), postedTruck: nil, stateCode: "MI", grossWeight: gross,
                                             onSeasonalRoadWhileFrostLawsActive: true), .mph(35))
        XCTAssertNil(SpeedRules.truckLimit(posted: nil, postedTruck: nil, stateCode: "MI", grossWeight: gross,
                                           onSeasonalRoadWhileFrostLawsActive: false))
    }

    func testOverSpeedUsesDisplayedWholeNumbers() {
        XCTAssertFalse(SpeedRules.isOver(.mph(65.4), limit: .mph(65)))
        XCTAssertTrue(SpeedRules.isOver(.mph(65.6), limit: .mph(65)))
    }
}
