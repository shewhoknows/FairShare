import XCTest
#if canImport(BillBanditCore)
@testable import BillBanditCore
#else
@testable import BillBandit
#endif

/// Shared factories so tests read like scenarios, not setup noise.
enum TestFactory {

    static func participant(_ id: String, name: String? = nil, kind: TripParticipant.Kind = .friend) -> TripParticipant {
        TripParticipant(id: id, kind: kind, displayName: name ?? id.capitalized)
    }

    static func trip(
        id: String = "trip-1",
        participants: [TripParticipant],
        currency: Currency = .inr,
        status: Trip.Status = .active
    ) -> Trip {
        Trip(
            id: id,
            name: "Test Trip",
            currency: currency,
            participants: participants,
            status: status,
            ownerProfileID: "owner",
            inviteCode: FriendCodeService.generate(kind: .tripInvite)
        )
    }

    static func expense(
        id: String = UUID().uuidString,
        tripID: String = "trip-1",
        title: String = "Expense",
        minorUnits: Int,
        currency: Currency = .inr,
        paidBy: String,
        included: [String],
        method: SplitMethod = .equal,
        createdAt: Date = Date()
    ) -> Expense {
        Expense(
            id: id,
            tripID: tripID,
            title: title,
            amount: Money(minorUnits: minorUnits, currency: currency),
            paidByParticipantID: paidBy,
            includedParticipantIDs: included,
            splitMethod: method,
            createdAt: createdAt
        )
    }
}
