import XCTest
@testable import TruckRules

/// The height and weight hard blocks. These are the rules the app must never break.
final class HardBlockTests: XCTestCase {
    let truck = TruckProfile.defaultSemi // 13'6" + 3" buffer, 80,000 lb
    let normal = TripConditions()

    private func height(_ feet: Double, _ inches: Double, _ source: DataSource = .nbi) -> RoadRestrictions {
        RoadRestrictions(maxHeight: .known(Length(feet: feet, inches: inches), source: source))
    }

    private func violations(_ road: RoadRestrictions, truck: TruckProfile? = nil, conditions: TripConditions? = nil,
                            localAccess: Bool = false) -> [Violation] {
        HardBlockRules.violations(on: road, for: truck ?? self.truck, conditions: conditions ?? normal,
                                  localAccessAllowed: localAccess)
    }

    // MARK: Profile

    func testDefaultProfileMatchesTheDriversTruck() {
        XCTAssertEqual(truck.height.totalInches, 162, accuracy: 1e-9)
        XCTAssertEqual(truck.workingHeight.totalInches, 165, accuracy: 1e-9)
        XCTAssertEqual(truck.grossWeight.pounds, 80_000, accuracy: 0.01)
        XCTAssertEqual(truck.axleCount, 5)
        XCTAssertEqual(truck.heaviestPerAxleWeight.pounds, 17_000, accuracy: 0.01)
        XCTAssertFalse(truck.hazmat)
    }

    func testBufferCanNeverGoNegative() {
        var t = truck
        t.heightBuffer = .inches(-6)
        XCTAssertEqual(t.heightBuffer.meters, 0)
        XCTAssertEqual(t.workingHeight, t.height)
        let made = TruckProfile(height: Length(feet: 13, inches: 6), heightBuffer: .inches(-1), width: truck.width,
                                length: truck.length, axleGroups: truck.axleGroups, hazmat: false)
        XCTAssertEqual(made.heightBuffer.meters, 0)
    }

    // MARK: Height

    func testClearanceBelowTruckIsBlocked() {
        guard case .blocked(let short) = ClearanceStatus.evaluate(height(13, 0).maxHeight, for: truck) else {
            return XCTFail("13'0\" should be blocked")
        }
        XCTAssertEqual(short.totalInches, 6, accuracy: 1e-6)
        XCTAssertFalse(violations(height(13, 0)).isEmpty)
        XCTAssertFalse(violations(height(12, 0)).isEmpty)
    }

    func testClearanceInsideTheBufferIsBlocked() {
        // 13'8" clears the bare truck by 2" but not the 3" buffer.
        if case .tight = ClearanceStatus.evaluate(height(13, 8).maxHeight, for: truck) {} else {
            XCTFail("13'8\" should be tight")
        }
        XCTAssertEqual(violations(height(13, 8)).count, 1)
        // Exactly the truck's height, zero room: blocked.
        XCTAssertFalse(violations(height(13, 6)).isEmpty)
    }

    func testClearanceAtOrAboveWorkingHeightIsAllowed() {
        XCTAssertTrue(violations(height(13, 9)).isEmpty, "13'9\" equals 13'6\" + 3\" buffer")
        XCTAssertTrue(violations(height(14, 2)).isEmpty, "146th Ave over US-131 is posted 14'2\"")
        XCTAssertTrue(violations(RoadRestrictions()).isEmpty, "no structure")
    }

    func testMetricClearanceJustUnderWorkingHeightIsBlocked() {
        // 4.19 m is 164.96 in, a hair under 13'9" (165 in).
        let road = RoadRestrictions(maxHeight: .known(Length(meters: 4.19), source: .osm))
        XCTAssertFalse(violations(road).isEmpty)
    }

    func testBiggerBufferBlocksMore() {
        var cautious = truck
        cautious.heightBuffer = .inches(6)
        // 6" buffer → working height 14'0". A 13'11" bridge clears the 3"
        // default but not the 6" buffer; 14'0" exactly is allowed for both.
        XCTAssertFalse(violations(height(13, 11), truck: cautious).isEmpty)
        XCTAssertTrue(violations(height(13, 11)).isEmpty)
        XCTAssertTrue(violations(height(14, 0), truck: cautious).isEmpty)
    }

    func testTallerTestTruckIsBlockedBy146thAve() {
        var tall = truck
        tall.height = Length(feet: 14, inches: 4)
        XCTAssertFalse(violations(height(14, 2), truck: tall).isEmpty)
    }

    func testUnknownClearanceIsFlaggedNotIgnored() {
        let road = RoadRestrictions(maxHeight: .unknown(lowestKnown: nil, reasons: ["no height listed"]))
        let v = violations(road)
        XCTAssertEqual(v, [.clearanceUnknown(lowestReported: nil)])
        XCTAssertTrue(v[0].isUnverified)
    }

    // MARK: Weight

    func testGrossOverLimitIsBlocked() {
        let road = RoadRestrictions(maxWeight: .known(.shortTons(20), source: .osm)) // 40,000 lb bridge
        XCTAssertEqual(violations(road), [.tooHeavy(limit: .shortTons(20), gross: truck.grossWeight)])
    }

    func testGrossExactlyAtLimitIsAllowed() {
        let road = RoadRestrictions(maxWeight: .known(.shortTons(40), source: .osm)) // 80,000 lb
        XCTAssertTrue(violations(road).isEmpty)
    }

    func testGrossJustOverLimitIsBlocked() {
        let road = RoadRestrictions(maxWeight: .known(.pounds(79_999), source: .osm))
        XCTAssertFalse(violations(road).isEmpty)
    }

    func testAxleLimitUsesPerAxleLoadOfTheTandem() {
        // Tandems carry 17,000 lb per axle.
        XCTAssertFalse(violations(RoadRestrictions(maxAxleLoad: .known(.pounds(16_000), source: .osm))).isEmpty)
        XCTAssertTrue(violations(RoadRestrictions(maxAxleLoad: .known(.pounds(18_000), source: .osm))).isEmpty)
    }

    func testUnknownWeightLimitIsUnverified() {
        let road = RoadRestrictions(maxWeight: .unknown(lowestKnown: nil, reasons: ["unreadable"]))
        XCTAssertEqual(violations(road), [.weightLimitUnknown])
    }

    func testFrostLawBlocksLoadedTruckOnSeasonalRoads() {
        let seasonal = RoadRestrictions(isSeasonalWeightRoad: true)
        XCTAssertTrue(violations(seasonal).isEmpty, "frost laws off")
        let frost = TripConditions(frostLawsActive: true)
        XCTAssertEqual(frost.frostLawPerAxleLimit.pounds, 11_700, accuracy: 0.01)
        XCTAssertFalse(violations(seasonal, conditions: frost).isEmpty)
        XCTAssertTrue(violations(RoadRestrictions(), conditions: frost).isEmpty, "all-season road")
    }

    // MARK: Size, access, hazmat

    func testLengthAndWidth() {
        XCTAssertFalse(violations(RoadRestrictions(maxLength: .known(Length(feet: 65), source: .osm))).isEmpty)
        XCTAssertTrue(violations(RoadRestrictions(maxLength: .known(Length(feet: 75), source: .osm))).isEmpty)
        XCTAssertFalse(violations(RoadRestrictions(maxWidth: .known(Length(feet: 8), source: .osm))).isEmpty)
        XCTAssertTrue(violations(RoadRestrictions(maxWidth: .known(Length(feet: 8, inches: 6), source: .osm))).isEmpty)
    }

    func testTruckAccess() {
        XCTAssertEqual(violations(RoadRestrictions(truckAccess: .no)), [.noTrucks])
        XCTAssertEqual(violations(RoadRestrictions(truckAccess: .destination)), [.trucksLocalAccessOnly])
        XCTAssertTrue(violations(RoadRestrictions(truckAccess: .destination), localAccess: true).isEmpty)
        XCTAssertEqual(violations(RoadRestrictions(truckAccess: .no), localAccess: true), [.noTrucks],
                       "hgv=no is never allowed, even for a delivery")
        XCTAssertTrue(violations(RoadRestrictions(truckAccess: .designated)).isEmpty)
    }

    func testOSMTruckAccessParsing() {
        XCTAssertEqual(TruckAccess(osm: "no"), .no)
        XCTAssertEqual(TruckAccess(osm: "private"), .no)
        XCTAssertEqual(TruckAccess(osm: "Designated"), .designated)
        XCTAssertEqual(TruckAccess(osm: "delivery"), .delivery)
        XCTAssertEqual(TruckAccess(osm: nil), .unspecified)
        XCTAssertEqual(TruckAccess(osm: "weird"), .unspecified)
    }

    func testHazmat() {
        let road = RoadRestrictions(hazmatForbidden: true)
        XCTAssertTrue(violations(road).isEmpty, "hazmat off")
        var loaded = truck
        loaded.hazmat = true
        XCTAssertEqual(violations(road, truck: loaded), [.hazmatForbidden])
    }

    func testDriverBlockedRoad() {
        XCTAssertEqual(violations(RoadRestrictions(blockedByDriver: true)), [.blockedByDriver])
    }
}
