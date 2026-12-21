import XCTest
@testable import TruckRules

final class LimitParsingTests: XCTestCase {
    private func inches(_ raw: String, file: StaticString = #filePath, line: UInt = #line) -> Double? {
        LimitParser.height(raw).value.map { ($0.totalInches * 1000).rounded() / 1000 }
    }

    func testFeetAndInchesForms() {
        for raw in [#"13'6""#, #"13' 6""#, "13'6", "13ft 6in", "13 ft 6 in", "13 feet 6 inches", "13\u{2032}6\u{2033}", "13’6”", "13'6''"] {
            XCTAssertEqual(inches(raw), 162, "parsing \(raw)")
        }
        XCTAssertEqual(inches("14'"), 168)
        XCTAssertEqual(inches("13.5'"), 162)
        XCTAssertEqual(inches(#"162""#), 162)
        XCTAssertEqual(inches("162 in"), 162)
    }

    func testMetricForms() {
        XCTAssertEqual(LimitParser.height("4.11").value?.meters ?? 0, 4.11, accuracy: 1e-9)
        XCTAssertEqual(LimitParser.height("4.11 m").value?.meters ?? 0, 4.11, accuracy: 1e-9)
        XCTAssertEqual(LimitParser.height("4,11").value?.meters ?? 0, 4.11, accuracy: 1e-9)
        XCTAssertEqual(LimitParser.height("3.8m").value?.meters ?? 0, 3.8, accuracy: 1e-9)
    }

    func testSpecialAndGarbageValuesAreUnknownNeverUnlimited() {
        for raw in ["default", "none", "below_default", "no_indications", "", "  ", "low", "13'6\" approx", "abc", "13'13\"", "13.5'6\""] {
            XCTAssertNil(LimitParser.height(raw).value, "'\(raw)' must be unknown")
        }
    }

    func testImplausibleNumbersAreUnknown() {
        // Bare "13" or "135" in the US is almost certainly feet or 13'5" with no
        // unit. As meters it would be a 13 m clearance: never trust it.
        XCTAssertNil(LimitParser.height("13").value)
        XCTAssertNil(LimitParser.height("135").value)
        XCTAssertNil(LimitParser.height("0.5").value)
    }

    func testMultipleValuesTakeTheLowest() {
        XCTAssertEqual(inches(#"14'0";13'2""#), 158)
        XCTAssertNil(LimitParser.height(#"14'0";junk"#).value)
    }

    func testWeightUnits() {
        XCTAssertEqual(LimitParser.weight("20").value?.metricTons ?? 0, 20, accuracy: 1e-9)
        XCTAssertEqual(LimitParser.weight("20 t").value?.metricTons ?? 0, 20, accuracy: 1e-9)
        XCTAssertEqual(LimitParser.weight("40 st").value?.pounds ?? 0, 80_000, accuracy: 0.01)
        XCTAssertEqual(LimitParser.weight("15 tons").value?.pounds ?? 0, 30_000, accuracy: 0.01)
        XCTAssertEqual(LimitParser.weight("80000 lbs").value?.pounds ?? 0, 80_000, accuracy: 0.01)
        XCTAssertEqual(LimitParser.weight("36287 kg").value?.kilograms ?? 0, 36_287, accuracy: 1e-9)
        XCTAssertNil(LimitParser.weight("heavy").value)
        XCTAssertNil(LimitParser.weight("none").value)
    }

    func testLengthDisplayRoundsDown() {
        XCTAssertEqual(Length(feet: 13, inches: 6).description, #"13'6""#)
        // 4.11 m is 161.8 in: it must display as 13'5", never round up to 13'6".
        XCTAssertEqual(Length(meters: 4.11).description, #"13'5""#)
    }
}
