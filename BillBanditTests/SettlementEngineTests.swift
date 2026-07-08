import XCTest
#if canImport(BillBanditCore)
@testable import BillBanditCore
#else
@testable import BillBandit
#endif

final class SettlementEngineTests: XCTestCase {

    func net(_ summary: TripLedgerSummary, _ id: String) -> Int {
        summary.balance(for: id)?.net ?? 0
    }

    func assertNetsSumToZero(_ summary: TripLedgerSummary, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(summary.balances.map(\.net).reduce(0, +), 0, "nets must sum to zero", file: file, line: line)
    }

    /// Applying every settlement instruction must bring every net to zero.
    func assertSettlementsSettle(_ summary: TripLedgerSummary, file: StaticString = #filePath, line: UInt = #line) {
        var nets = Dictionary(uniqueKeysWithValues: summary.balances.map { ($0.participantID, $0.net) })
        for instruction in summary.settlements {
            nets[instruction.fromParticipantID, default: 0] += instruction.amountMinorUnits
            nets[instruction.toParticipantID, default: 0] -= instruction.amountMinorUnits
        }
        for (id, value) in nets {
            XCTAssertEqual(value, 0, "\(id) not settled", file: file, line: line)
        }
    }

    // MARK: - Scenarios

    func testOnePayerEqualSplit() throws {
        let trip = TestFactory.trip(participants: ["a", "b", "c"].map { TestFactory.participant($0) })
        let expenses = [TestFactory.expense(minorUnits: 3000, paidBy: "a", included: ["a", "b", "c"])]
        let summary = try SettlementEngine.summarize(trip: trip, expenses: expenses)

        XCTAssertEqual(summary.totalSpend, 3000)
        XCTAssertEqual(net(summary, "a"), 2000)
        XCTAssertEqual(net(summary, "b"), -1000)
        XCTAssertEqual(net(summary, "c"), -1000)
        assertNetsSumToZero(summary)
        assertSettlementsSettle(summary)
        XCTAssertEqual(summary.settlements.count, 2)
    }

    func testMultiplePayersEqualSplit() throws {
        let trip = TestFactory.trip(participants: ["a", "b"].map { TestFactory.participant($0) })
        let expenses = [
            TestFactory.expense(minorUnits: 4000, paidBy: "a", included: ["a", "b"]),
            TestFactory.expense(minorUnits: 1000, paidBy: "b", included: ["a", "b"]),
        ]
        let summary = try SettlementEngine.summarize(trip: trip, expenses: expenses)
        XCTAssertEqual(net(summary, "a"), 1500)
        XCTAssertEqual(net(summary, "b"), -1500)
        XCTAssertEqual(summary.settlements, [
            SettlementInstruction(fromParticipantID: "b", toParticipantID: "a", amountMinorUnits: 1500),
        ])
    }

    func testPayerNotIncludedInSplit() throws {
        let trip = TestFactory.trip(participants: ["payer", "b", "c"].map { TestFactory.participant($0) })
        let expenses = [TestFactory.expense(minorUnits: 2000, paidBy: "payer", included: ["b", "c"])]
        let summary = try SettlementEngine.summarize(trip: trip, expenses: expenses)
        XCTAssertEqual(net(summary, "payer"), 2000)
        XCTAssertEqual(net(summary, "b"), -1000)
        assertSettlementsSettle(summary)
    }

    func testMixedMethodsAcrossOneTrip() throws {
        let trip = TestFactory.trip(participants: ["a", "b", "c"].map { TestFactory.participant($0) })
        let expenses = [
            TestFactory.expense(minorUnits: 90_000, paidBy: "a", included: ["a", "b", "c"]),
            TestFactory.expense(minorUnits: 50_000, paidBy: "b", included: ["a", "b"],
                                method: .exactAmounts(["a": 20_000, "b": 30_000])),
            TestFactory.expense(minorUnits: 40_000, paidBy: "c", included: ["a", "b", "c"],
                                method: .percentages(["a": 2500, "b": 2500, "c": 5000])),
            TestFactory.expense(minorUnits: 30_000, paidBy: "a", included: ["b", "c"],
                                method: .shares(["b": 2, "c": 1])),
            TestFactory.expense(minorUnits: 10_000, paidBy: "b", included: [], method: .payerOnly),
        ]
        let summary = try SettlementEngine.summarize(trip: trip, expenses: expenses)
        XCTAssertEqual(summary.totalSpend, 220_000)
        assertNetsSumToZero(summary)
        assertSettlementsSettle(summary)
    }

    func testOddPaiseRoundingStillNetsToZero() throws {
        let trip = TestFactory.trip(participants: ["a", "b", "c"].map { TestFactory.participant($0) })
        let expenses = [
            TestFactory.expense(minorUnits: 100, paidBy: "a", included: ["a", "b", "c"]),
            TestFactory.expense(minorUnits: 1001, paidBy: "b", included: ["a", "b", "c"]),
            TestFactory.expense(minorUnits: 33_333, paidBy: "c", included: ["a", "b"]),
        ]
        let summary = try SettlementEngine.summarize(trip: trip, expenses: expenses)
        assertNetsSumToZero(summary)
        assertSettlementsSettle(summary)
    }

    func testRemovedParticipantWithHistoryStillCounted() throws {
        // "ghost" was removed from the trip after paying — their balance must
        // still exist so the books stay balanced.
        var ghost = TestFactory.participant("ghost")
        ghost.membership = .removed
        let trip = TestFactory.trip(participants: [TestFactory.participant("a"), ghost])
        let expenses = [TestFactory.expense(minorUnits: 2000, paidBy: "ghost", included: ["a", "ghost"])]
        let summary = try SettlementEngine.summarize(trip: trip, expenses: expenses)
        XCTAssertEqual(net(summary, "ghost"), 1000)
        assertNetsSumToZero(summary)
        assertSettlementsSettle(summary)
    }

    func testParticipantOnlyInExpensesStillCounted() throws {
        // Expense references someone no longer on the trip at all.
        let trip = TestFactory.trip(participants: [TestFactory.participant("a")])
        let expenses = [TestFactory.expense(minorUnits: 1000, paidBy: "vanished", included: ["a"])]
        let summary = try SettlementEngine.summarize(trip: trip, expenses: expenses)
        XCTAssertEqual(net(summary, "vanished"), 1000)
        XCTAssertEqual(net(summary, "a"), -1000)
        assertSettlementsSettle(summary)
    }

    func testEditedExpenseRecomputes() throws {
        let trip = TestFactory.trip(participants: ["a", "b"].map { TestFactory.participant($0) })
        var expense = TestFactory.expense(id: "e1", minorUnits: 1000, paidBy: "a", included: ["a", "b"])

        let before = try SettlementEngine.summarize(trip: trip, expenses: [expense])
        XCTAssertEqual(net(before, "b"), -500)

        expense.amount = Money(minorUnits: 3000, currency: .inr)
        let after = try SettlementEngine.summarize(trip: trip, expenses: [expense])
        XCTAssertEqual(net(after, "b"), -1500)
    }

    func testDeletedExpenseRecomputes() throws {
        let trip = TestFactory.trip(participants: ["a", "b"].map { TestFactory.participant($0) })
        let e1 = TestFactory.expense(id: "e1", minorUnits: 1000, paidBy: "a", included: ["a", "b"])
        let e2 = TestFactory.expense(id: "e2", minorUnits: 500, paidBy: "b", included: ["a", "b"])

        let both = try SettlementEngine.summarize(trip: trip, expenses: [e1, e2])
        XCTAssertEqual(net(both, "a"), 250)

        let one = try SettlementEngine.summarize(trip: trip, expenses: [e1])
        XCTAssertEqual(net(one, "a"), 500)
        XCTAssertEqual(one.totalSpend, 1000)
    }

    func testZeroExpenses() throws {
        let trip = TestFactory.trip(participants: ["a", "b"].map { TestFactory.participant($0) })
        let summary = try SettlementEngine.summarize(trip: trip, expenses: [])
        XCTAssertEqual(summary.totalSpend, 0)
        XCTAssertTrue(summary.settlements.isEmpty)
        assertNetsSumToZero(summary)
    }

    func testOneParticipantTripNeverOwesAnyone() throws {
        let trip = TestFactory.trip(participants: [TestFactory.participant("solo")])
        let expenses = [TestFactory.expense(minorUnits: 5000, paidBy: "solo", included: ["solo"])]
        let summary = try SettlementEngine.summarize(trip: trip, expenses: expenses)
        XCTAssertEqual(net(summary, "solo"), 0)
        XCTAssertTrue(summary.settlements.isEmpty)
    }

    func testGuestAndInvitedParticipantsSettleLikeAnyoneElse() throws {
        let guest = TestFactory.participant("guest", kind: .guest)
        var invited = TestFactory.participant("invited", kind: .invited)
        invited.membership = .pending
        let me = TestFactory.participant("me", kind: .currentUser)

        let trip = TestFactory.trip(participants: [me, guest, invited])
        let expenses = [TestFactory.expense(minorUnits: 3000, paidBy: "me", included: ["me", "guest", "invited"])]
        let summary = try SettlementEngine.summarize(trip: trip, expenses: expenses)
        XCTAssertEqual(net(summary, "guest"), -1000)
        XCTAssertEqual(net(summary, "invited"), -1000)
        assertSettlementsSettle(summary)
    }

    func testGreedySimplificationMinimizesHops() {
        // a +3000, b -1000, c -2000 → exactly 2 payments, not 3.
        let balances = [
            ParticipantBalance(participantID: "a", paid: 3000, owes: 0),
            ParticipantBalance(participantID: "b", paid: 0, owes: 1000),
            ParticipantBalance(participantID: "c", paid: 0, owes: 2000),
        ]
        let instructions = SettlementEngine.simplify(balances: balances)
        XCTAssertEqual(instructions.count, 2)
        XCTAssertEqual(instructions.first?.fromParticipantID, "c") // largest debtor first
        XCTAssertEqual(instructions.map(\.amountMinorUnits).reduce(0, +), 3000)
    }

    func testSimplifyIsDeterministic() {
        let balances = [
            ParticipantBalance(participantID: "b", paid: 500, owes: 0),
            ParticipantBalance(participantID: "a", paid: 500, owes: 0),
            ParticipantBalance(participantID: "c", paid: 0, owes: 1000),
        ]
        let first = SettlementEngine.simplify(balances: balances)
        let second = SettlementEngine.simplify(balances: balances)
        XCTAssertEqual(first, second)
        // Equal credit ties broken by id: "a" before "b".
        XCTAssertEqual(first.first?.toParticipantID, "a")
    }
}
