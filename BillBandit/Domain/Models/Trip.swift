import Foundation

/// A shared trip ledger. The trip owns its participants and currency;
/// expenses hang off the trip via `Expense.tripID`.
public struct Trip: Identifiable, Hashable, Codable, Sendable {
    public enum Status: String, Codable, Sendable {
        /// Open for edits; expenses can be added freely.
        case active
        /// The bill is stamped. Protected from accidental edits, but can be
        /// intentionally reopened.
        case finalized
    }

    public var id: String
    public var name: String
    public var destination: String?
    public var startDate: Date
    public var endDate: Date
    public var currency: Currency
    public var participants: [TripParticipant]
    public var status: Status
    /// Profile id of the trip creator. Owners can finalize/reopen/delete.
    public var ownerProfileID: String
    /// Short join code used in invite links, e.g. "TR-7GKX-Q2NM".
    public var inviteCode: String
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        name: String,
        destination: String? = nil,
        startDate: Date = Date(),
        endDate: Date = Date(),
        currency: Currency = .inr,
        participants: [TripParticipant] = [],
        status: Status = .active,
        ownerProfileID: String,
        inviteCode: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.destination = destination
        self.startDate = startDate
        self.endDate = endDate
        self.currency = currency
        self.participants = participants
        self.status = status
        self.ownerProfileID = ownerProfileID
        self.inviteCode = inviteCode
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var isFinalized: Bool { status == .finalized }

    /// Participants who are not removed — the people balances are computed for.
    public var activeParticipants: [TripParticipant] {
        participants.filter(\.isCountable)
    }

    public func participant(withID id: String) -> TripParticipant? {
        participants.first { $0.id == id }
    }

    public func displayName(forParticipantID id: String) -> String {
        participant(withID: id)?.displayName ?? "Former member"
    }
}
