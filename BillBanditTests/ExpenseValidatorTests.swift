import XCTest
#if canImport(BillBanditCore)
@testable import BillBanditCore
#else
@testable import BillBandit
#endif

final class ExpenseValidatorTests: XCTestCase {

    var trip: Trip {
        TestFactory.trip(participants: ["a", "b"].map { TestFactory.participant($0) })
    }

    func fields(_ problems: [ExpenseValidator.Problem]) -> Set<ExpenseValidator.Problem.Field> {
        Set(problems.map(\.field))
    }

    func testValidExpensePasses() {
        let expense = TestFactory.expense(minorUnits: 1000, paidBy: "a", included: ["a", "b"])
        XCTAssertTrue(ExpenseValidator.validate(expense, in: trip).isEmpty)
    }

    func testEmptyTitleFlagged() {
        let expense = TestFactory.expense(title: "   ", minorUnits: 1000, paidBy: "a", included: ["a"])
        XCTAssertTrue(fields(ExpenseValidator.validate(expense, in: trip)).contains(.title))
    }

    func testNegativeAndZeroAmountsFlagged() {
        for amount in [0, -500] {
            let expense = TestFactory.expense(minorUnits: amount, paidBy: "a", included: ["a"])
            XCTAssertTrue(fields(ExpenseValidator.validate(expense, in: trip)).contains(.amount), "\(amount)")
        }
    }

    func testCurrencyMismatchFlagged() {
        let expense = TestFactory.expense(minorUnits: 1000, currency: .usd, paidBy: "a", included: ["a"])
        XCTAssertTrue(fields(ExpenseValidator.validate(expense, in: trip)).contains(.currency))
    }

    func testUnknownPayerFlagged() {
        let expense = TestFactory.expense(minorUnits: 1000, paidBy: "stranger", included: ["a"])
        XCTAssertTrue(fields(ExpenseValidator.validate(expense, in: trip)).contains(.payer))
    }

    func testNoIncludedParticipantsFlagged() {
        let expense = TestFactory.expense(minorUnits: 1000, paidBy: "a", included: [])
        XCTAssertTrue(fields(ExpenseValidator.validate(expense, in: trip)).contains(.participants))
    }

    func testPayerOnlyNeedsNoIncludedParticipants() {
        let expense = TestFactory.expense(minorUnits: 1000, paidBy: "a", included: [], method: .payerOnly)
        XCTAssertTrue(ExpenseValidator.validate(expense, in: trip).isEmpty)
    }

    func testExactAmountsMismatchFlagged() {
        let expense = TestFactory.expense(
            minorUnits: 1000, paidBy: "a", included: ["a", "b"],
            method: .exactAmounts(["a": 400, "b": 500])
        )
        XCTAssertTrue(fields(ExpenseValidator.validate(expense, in: trip)).contains(.split))
    }

    func testPercentagesNotHundredFlagged() {
        let expense = TestFactory.expense(
            minorUnits: 1000, paidBy: "a", included: ["a", "b"],
            method: .percentages(["a": 5000, "b": 4900])
        )
        XCTAssertTrue(fields(ExpenseValidator.validate(expense, in: trip)).contains(.split))
    }

    func testSharesMissingFlagged() {
        let expense = TestFactory.expense(
            minorUnits: 1000, paidBy: "a", included: ["a", "b"],
            method: .shares(["a": 1])
        )
        XCTAssertTrue(fields(ExpenseValidator.validate(expense, in: trip)).contains(.split))
    }

    func testTripValidator() {
        XCTAssertFalse(TripValidator.validate(name: " ", startDate: Date(), endDate: Date()).isEmpty)
        XCTAssertFalse(
            TripValidator.validate(
                name: "Goa",
                startDate: Date(),
                endDate: Date(timeIntervalSinceNow: -86_400)
            ).isEmpty
        )
        XCTAssertTrue(TripValidator.validate(name: "Goa", startDate: Date(), endDate: Date()).isEmpty)
    }

    func testBasisPointFormatting() {
        XCTAssertEqual(ExpenseValidator.formatBasisPoints(10_000), "100")
        XCTAssertEqual(ExpenseValidator.formatBasisPoints(9_950), "99.50")
        XCTAssertEqual(ExpenseValidator.formatBasisPoints(3_333), "33.33")
    }
}
