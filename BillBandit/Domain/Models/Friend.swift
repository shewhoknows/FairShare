import Foundation

/// Someone in the current user's circle. Friends are real people records —
/// not free-typed strings — so trips, invites and balances stay attached to
/// the same identity everywhere.
public struct Friend: Identifiable, Hashable, Codable, Sendable {
    public enum Status: String, Codable, Sendable {
        /// A mutual friend with a real profile on the backend.
        case active
        /// Invited (by email/phone/contact) but has not joined BillBandit yet.
        case invitedPending
        /// Existed once, since removed or deactivated. Kept so old expenses
        /// keep their names and history stays intact.
        case inactive
    }

    public var id: String
    /// Backend profile id once they have joined; nil while invite is pending.
    public var profileID: String?
    public var displayName: String
    public var email: String?
    public var phone: String?
    /// Their friend code, if they joined via code exchange.
    public var friendCode: String?
    public var status: Status
    public var addedAt: Date

    public init(
        id: String = UUID().uuidString,
        profileID: String? = nil,
        displayName: String,
        email: String? = nil,
        phone: String? = nil,
        friendCode: String? = nil,
        status: Status = .active,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.profileID = profileID
        self.displayName = displayName
        self.email = email
        self.phone = phone
        self.friendCode = friendCode
        self.status = status
        self.addedAt = addedAt
    }

    public var initials: String {
        let parts = displayName.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first.map(String.init) }
        return letters.isEmpty ? "?" : letters.joined().uppercased()
    }
}
