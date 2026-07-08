import XCTest
#if canImport(BillBanditCore)
@testable import BillBanditCore
#else
@testable import BillBandit
#endif

final class MoneyTests: XCTestCase {

    func testMajorToMinorConversion() {
        XCTAssertEqual(Money(major: Decimal(string: "12.50")!, currency: .inr).minorUnits, 1250)
        XCTAssertEqual(Money(major: Decimal(string: "0.01")!, currency: .inr).minorUnits, 1)
        XCTAssertEqual(Money(major: Decimal(string: "1000")!, currency: .inr).minorUnits, 100_000)
    }

    func testZeroDecimalCurrency() {
        // JPY has no minor units: ¥1250 is 1250 minor units.
        XCTAssertEqual(Money(major: 1250, currency: .jpy).minorUnits, 1250)
        XCTAssertEqual(Currency.jpy.minorUnitsPerMajor, 1)
    }

    func testRoundingHalfAwayFromZero() {
        XCTAssertEqual(Money(major: Decimal(string: "0.005")!, currency: .inr).minorUnits, 1)
        XCTAssertEqual(Money(major: Decimal(string: "0.004")!, currency: .inr).minorUnits, 0)
    }

    func testArithmetic() {
        let a = Money(minorUnits: 1000, currency: .inr)
        let b = Money(minorUnits: 250, currency: .inr)
        XCTAssertEqual((a + b).minorUnits, 1250)
        XCTAssertEqual((a - b).minorUnits, 750)
        XCTAssertEqual((-a).minorUnits, -1000)
        XCTAssertTrue(b < a)
    }

    func testFormattingSignsAndSymbol() {
        let positive = Money(minorUnits: 125_000, currency: .inr)
        XCTAssertTrue(positive.formatted.contains("₹"))
        XCTAssertTrue(positive.signedFormatted.hasPrefix("+"))

        let negative = Money(minorUnits: -125_000, currency: .inr)
        XCTAssertTrue(negative.formatted.hasPrefix("−"))
    }

    func testCodableRoundTrip() throws {
        let original = Money(minorUnits: 123_456, currency: .inr)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Money.self, from: data)
        XCTAssertEqual(original, decoded)
    }
}
