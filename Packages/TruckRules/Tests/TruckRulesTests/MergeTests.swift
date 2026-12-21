import XCTest
@testable import TruckRules

final class MergeTests: XCTestCase {
    private func obs(_ source: DataSource, _ raw: String, verified: Bool = false) -> SourceReading<Length> {
        SourceReading(source: source, limit: LimitParser.height(raw), isDriverVerification: verified)
    }

    func testNoObservationsMeansNoRestriction() {
        let merged: Limit<Length> = RestrictionMerge.merge([])
        XCTAssertEqual(merged, Limit<Length>.none)
    }

    func testLowestValueWinsAndKeepsItsSource() {
        // OSM says 14'0", NBI says 13'10": NBI wins.
        let merged = RestrictionMerge.merge([obs(.osm, "14'"), obs(.nbi, #"13'10""#)])
        XCTAssertEqual(merged, .known(Length(feet: 13, inches: 10), source: .nbi))
    }

    func testMeasuredAndSignedHeightsTakeTheLower() {
        let merged = RestrictionMerge.merge([obs(.osm, "4.27"), obs(.osmPhysical, "4.20")])
        XCTAssertEqual(merged, .known(Length(meters: 4.20), source: .osmPhysical))
    }

    func testAnyUnreadableReportMakesItUnknown() {
        let merged = RestrictionMerge.merge([obs(.nbi, #"13'10""#), obs(.osm, "default")])
        guard case .unknown(let lowest, let reasons) = merged else { return XCTFail("expected unknown") }
        XCTAssertEqual(lowest, Length(feet: 13, inches: 10))
        XCTAssertEqual(reasons.count, 1)
    }

    func testDriverVerificationSettlesUnknownButNeverRaisesAValue() {
        // Bridge listed in NBI as 13'10", OSM tag unreadable, driver checked the sign: 14'0".
        let merged = RestrictionMerge.merge([
            obs(.nbi, #"13'10""#), obs(.osm, "junk"), obs(.driver, "14'", verified: true),
        ])
        XCTAssertEqual(merged, .known(Length(feet: 13, inches: 10), source: .nbi))
    }

    func testDriverCanLowerAValue() {
        let merged = RestrictionMerge.merge([obs(.nbi, "14'"), obs(.driver, #"13'8""#)])
        XCTAssertEqual(merged, .known(Length(feet: 13, inches: 8), source: .driver))
    }

    func testStructureWithOnlyUnknownReports() {
        let merged = RestrictionMerge.merge([obs(.fra, "")])
        XCTAssertEqual(merged, .unknown(lowestKnown: nil, reasons: ["\(DataSource.fra.rawValue): empty"]))
    }
}
