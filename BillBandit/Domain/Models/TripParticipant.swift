import Foundation

/// A person on a trip. Participants are identities, not strings: they link
/// back to the signed-in user, a saved friend, an invited person, or — as a
/// deliberate fallback — a guest who hasn't been invited yet.
public struct TripParticipant: Identifiable, Hashable, Codable, Sendable {
    public enum Kind: String, Codable, Sendable {
        /// The signed-in user.
        case currentUser
        /// A saved friend with an active profile.
        case friend
        /// Someone invited (link, code, email/phone) who hasn't joined yet.
        case invited
        /// A name-only placeholder. Allowed for MVP usability, always shown
        /// with a "guest" treatment so it never masquerades as a real member.
        case guest
    }

    public enum Membership: String, Codable, Sendable {
        /// Fully joined and syncing.
        case joined
        /// Invite sent or link shared; waiting on them.
        case pending
        /// Removed from the trip. The record is kept so historical expenses
        /// that reference this participant still resolve and compute.
        case removed
    }

    public var id: String
    public var kind: Kind
    /// Backend profile id (current user / joined friends), if any.
    public var profileID: String?
    /// Local friend record id, if this participant came from the friends list.
    public var friendID: String?
    /// What shows on receipts. Editable per-trip (a nickname) without touching
    /// the underlying friend/profile, so renaming never breaks past expenses.
    public var displayName: String
    public var membership: Membership
    public var addedAt: Date

    public init(
        id: String = UUID().uuidString,
        kind: Kind,
        profileID: String? = nil,
        friendID: String? = nil,
        displayName: String,
        membership: Membership = .joined,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.profileID = profileID
        self.friendID = friendID
        self.displayName = displayName
        self.membership = membership
        self.addedAt = addedAt
    }

    public var initials: String {
        let parts = displayName.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first.map(String.init) }
        return letters.isEmpty ? "?" : letters.joined().uppercased()
    }

    public var isCountable: Bool { membership != .removed }

    // MARK: - Factories

    public static func currentUser(_ profile: UserProfile) -> TripParticipant {
        TripParticipant(
            kind: .currentUser,
            profileID: profile.id,
            displayName: profile.displayName
        )
    }

    public static func from(friend: Friend) -> TripParticipant {
        TripParticipant(
            kind: friend.status == .invitedPending ? .invited : .friend,
            profileID: friend.profileID,
            friendID: friend.id,
            displayName: friend.displayName,
            membership: friend.status == .invitedPending ? .pending : .joined
        )
    }

    public static func guest(named name: String) -> TripParticipant {
        TripParticipant(kind: .guest, displayName: name, membership: .joined)
    }

    public static func invited(named name: String, email: String? = nil) -> TripParticipant {
        TripParticipant(kind: .invited, displayName: name, membership: .pending)
    }
}
