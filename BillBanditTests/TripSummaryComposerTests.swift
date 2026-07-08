import XCTest
#if canImport(BillBanditCore)
@testable import BillBanditCore
#else
@testable import BillBandit
#endif

final class TripSummaryComposerTests: XCTestCase {

    func testSummaryContainsTotalsBalancesAndSettlements() throws {
        let participants = [
            TestFactory.participant("a", name: "Asha"),
            TestFactory.participant("b", name: "Bilal"),
        ]
        let trip = TestFactory.trip(participants: participants)
        let expenses = [TestFactory.expense(minorUnits: 200_000, paidBy: "a", included: ["a", "b"])]
        let summary = try SettlementEngine.summarize(trip: trip, expenses: expenses)

        let text = TripSummaryComposer.summaryText(trip: trip, summary: summary)
        XCTAssertTrue(text.contains("TEST TRIP"))
        XCTAssertTrue(text.contains("₹2,000.00"), text)
        XCTAssertTrue(text.contains("Bilal pays Asha ₹1,000.00"), text)
        XCTAssertTrue(text.contains("BillBandit"))
    }

    func testAllSquareMessageWhenNoDebts() throws {
        let trip = TestFactory.trip(participants: [TestFactory.participant("solo")])
        let summary = try SettlementEngine.summarize(trip: trip, expenses: [])
        let text = TripSummaryComposer.summaryText(trip: trip, summary: summary)
        XCTAssertTrue(text.contains("Nobody owes anybody"))
    }

    func testInviteTextContainsLinkAndCode() throws {
        let trip = SeedData.make().trips[0]
        let link = try XCTUnwrap(InviteLinkService.link(forTripInviteCode: trip.inviteCode))
        let text = TripSummaryComposer.inviteText(trip: trip, link: link)
        XCTAssertTrue(text.contains(link.webURL.absoluteString))
        XCTAssertTrue(text.contains(trip.inviteCode))
        XCTAssertTrue(text.contains(trip.name))
    }

    func testFriendCodeTextContainsCode() {
        let text = TripSummaryComposer.friendCodeText(profile: SeedData.currentUser)
        XCTAssertTrue(text.contains(SeedData.currentUser.friendCode))
    }
}
