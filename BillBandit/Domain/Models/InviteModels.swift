import Foundation

/// A parsed, validated friend code (e.g. "BB-K4TR-9XWM").
/// Construction goes through `FriendCodeService` so an instance always
/// represents a well-formed code.
public struct FriendCode: Hashable, Codable, Sendable, CustomStringConvertible {
    public let value: String

    /// Internal-ish initializer: `FriendCodeService.parse` is the public door.
    public init(validated value: String) {
        self.value = value
    }

    public var description: String { value }
}

/// A shareable link that joins a specific trip (not just "download the app").
public struct TripInviteLink: Hashable, Codable, Sendable {
    /// The trip's short invite code, e.g. "TR-7GKX-Q2NM".
    public let tripInviteCode: String
    /// Universal-link form: https://billbandit.app/join/TR-7GKX-Q2NM
    public let webURL: URL
    /// Custom-scheme form: billbandit://join/TR-7GKX-Q2NM
    public let appURL: URL

    public init(tripInviteCode: String, webURL: URL, appURL: URL) {
        self.tripInviteCode = tripInviteCode
        self.webURL = webURL
        self.appURL = appURL
    }
}

/// A pending "join this trip" invitation living on the backend, so that a
/// person who taps a link or enters a code lands in the right trip.
public struct TripInvite: Identifiable, Hashable, Codable, Sendable {
    public enum State: String, Codable, Sendable {
        case pending
        case accepted
        case revoked
    }

    public var id: String
    public var tripID: String
    public var invitedName: String
    public var invitedEmail: String?
    public var invitedPhone: String?
    /// Participant slot reserved for this person on the trip.
    public var participantID: String
    public var state: State
    public var createdAt: Date

    public init(
        id: String = UUID().uuidString,
        tripID: String,
        invitedName: String,
        invitedEmail: String? = nil,
        invitedPhone: String? = nil,
        participantID: String,
        state: State = .pending,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.tripID = tripID
        self.invitedName = invitedName
        self.invitedEmail = invitedEmail
        self.invitedPhone = invitedPhone
        self.participantID = participantID
        self.state = state
        self.createdAt = createdAt
    }
}
