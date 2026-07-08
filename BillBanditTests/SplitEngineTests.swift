import XCTest
#if canImport(BillBanditCore)
@testable import BillBanditCore
#else
@testable import BillBandit
#endif

final class SplitEngineTests: XCTestCase {

    // MARK: - Equal splits

    func testEqualSplitDividesEvenly() throws {
        let expense = TestFactory.expense(minorUnits: 3000, paidBy: "a", included: ["a", "b", "c"])
        let owed = try SplitEngine.owedAmounts(for: expense)
        XCTAssertEqual(owed, ["a": 1000, "b": 1000, "c": 1000])
    }

    func testEqualSplitOddPaiseSumExactlyAndSpreadDeterministically() throws {
        // ₹1,237.00 across 3 → 41233.33…; two people pay 41234, one pays 41233 — wait,
        // 123700 / 3 = 41233 r 1: exactly one person carries the extra paisa.
        let expense = TestFactory.expense(minorUnits: 123_700, paidBy: "a", included: ["a", "b", "c"])
        let owed = try SplitEngine.owedAmounts(for: expense)
        XCTAssertEqual(owed.values.reduce(0, +), 123_700)
        XCTAssertEqual(owed.values.sorted(), [41_233, 41_233, 41_234])

        // Deterministic: same input → same result, every time.
        let again = try SplitEngine.owedAmounts(for: expense)
        XCTAssertEqual(owed, again)
    }

    func testEqualSplitDuplicateParticipantIDsAreIgnored() throws {
        let expense = TestFactory.expense(minorUnits: 3000, paidBy: "a", included: ["a", "b", "b", "a", "c"])
        let owed = try SplitEngine.owedAmounts(for: expense)
        XCTAssertEqual(owed, ["a": 1000, "b": 1000, "c": 1000])
    }

    func testSingleParticipantOwesEverything() throws {
        let expense = TestFactory.expense(minorUnits: 9_999, paidBy: "a", included: ["a"])
        let owed = try SplitEngine.owedAmounts(for: expense)
        XCTAssertEqual(owed, ["a": 9_999])
    }

    // MARK: - Payer not included

    func testPayerNotIncludedInSplitStillWorks() throws {
        // The payer covered others entirely; they owe nothing themselves.
        let expense = TestFactory.expense(minorUnits: 2000, paidBy: "payer", included: ["b", "c"])
        let owed = try SplitEngine.owedAmounts(for: expense)
        XCTAssertEqual(owed, ["b": 1000, "c": 1000])
        XCTAssertNil(owed["payer"])
    }

    // MARK: - Exact amounts

    func testExactAmountsMustTotalExpense() throws {
        let good = TestFactory.expense(
            minorUnits: 5000, paidBy: "a", included: ["a", "b"],
            method: .exactAmounts(["a": 3500, "b": 1500])
        )
        XCTAssertEqual(try SplitEngine.owedAmounts(for: good), ["a": 3500, "b": 1500])

        let bad = TestFactory.expense(
            minorUnits: 5000, paidBy: "a", included: ["a", "b"],
            method: .exactAmounts(["a": 3500, "b": 1000])
        )
        XCTAssertThrowsError(try SplitEngine.owedAmounts(for: bad))
    }

    // MARK: - Percentages

    func testPercentagesSplit() throws {
        let expense = TestFactory.expense(
            minorUnits: 187_500, paidBy: "a", included: ["a", "b"],
            method: .percentages(["a": 6000, "b": 4000]) // 60% / 40%
        )
        let owed = try SplitEngine.owedAmounts(for: expense)
        XCTAssertEqual(owed, ["a": 112_500, "b": 75_000])
    }

    func testPercentagesMustTotalHundred() {
        let expense = TestFactory.expense(
            minorUnits: 1000, paidBy: "a", included: ["a", "b"],
            method: .percentages(["a": 5000, "b": 4000])
        )
        XCTAssertThrowsError(try SplitEngine.owedAmounts(for: expense))
    }

    func testThirdsPercentagesRoundExactly() throws {
        // 33.34% + 33.33% + 33.33% of ₹100: must sum exactly to 10000 paise.
        let expense = TestFactory.expense(
            minorUnits: 10_000, paidBy: "a", included: ["a", "b", "c"],
            method: .percentages(["a": 3334, "b": 3333, "c": 3333])
        )
        let owed = try SplitEngine.owedAmounts(for: expense)
        XCTAssertEqual(owed.values.reduce(0, +), 10_000)
    }

    // MARK: - Shares

    func testSharesSplit() throws {
        // A has 2 shares, B has 1 → A owes 2/3.
        let expense = TestFactory.expense(
            minorUnits: 240_000, paidBy: "a", included: ["a", "b"],
            method: .shares(["a": 2, "b": 1])
        )
        let owed = try SplitEngine.owedAmounts(for: expense)
        XCTAssertEqual(owed, ["a": 160_000, "b": 80_000])
    }

    func testSharesWithRemainderSumExactly() throws {
        let expense = TestFactory.expense(
            minorUnits: 1000, paidBy: "a", included: ["a", "b", "c"],
            method: .shares(["a": 1, "b": 1, "c": 1])
        )
        let owed = try SplitEngine.owedAmounts(for: expense)
        XCTAssertEqual(owed.values.reduce(0, +), 1000)
        // 1000/3 = 333 r 1 → one person pays 334.
        XCTAssertEqual(owed.values.sorted(), [333, 333, 334])
    }

    func testSharesMissingWeightThrows() {
        let expense = TestFactory.expense(
            minorUnits: 1000, paidBy: "a", included: ["a", "b"],
            method: .shares(["a": 2])
        )
        XCTAssertThrowsError(try SplitEngine.owedAmounts(for: expense))
    }

    // MARK: - Payer only

    func testPayerOnlyAssignsAllToPayer() throws {
        let expense = TestFactory.expense(minorUnits: 85_000, paidBy: "me", included: [], method: .payerOnly)
        let owed = try SplitEngine.owedAmounts(for: expense)
        XCTAssertEqual(owed, ["me": 85_000])
    }

    // MARK: - Guards

    func testNoParticipantsThrows() {
        let expense = TestFactory.expense(minorUnits: 1000, paidBy: "a", included: [])
        XCTAssertThrowsError(try SplitEngine.owedAmounts(for: expense))
    }

    func testZeroAmountThrows() {
        let expense = TestFactory.expense(minorUnits: 0, paidBy: "a", included: ["a"])
        XCTAssertThrowsError(try SplitEngine.owedAmounts(for: expense))
    }

    // MARK: - Property-ish sweep

    func testEqualSplitAlwaysSumsExactly() throws {
        for total in [1, 7, 99, 101, 12_345, 99_999, 100_001] {
            for count in 1...9 {
                let ids = (0..<count).map { "p\($0)" }
                let expense = TestFactory.expense(minorUnits: total, paidBy: "p0", included: ids)
                let owed = try SplitEngine.owedAmounts(for: expense)
                XCTAssertEqual(owed.values.reduce(0, +), total, "total \(total) across \(count)")
                // Fairness: max−min ≤ 1 minor unit.
                XCTAssertLessThanOrEqual(owed.values.max()! - owed.values.min()!, 1)
            }
        }
    }
}
