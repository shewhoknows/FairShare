import Foundation

/// The signed-in person. Backed by Sign in with Apple in production; seeded
/// profiles are used in development mode and previews.
public struct UserProfile: Identifiable, Hashable, Codable, Sendable {
    public var id: String
    /// Stable identifier from Sign in with Apple (`ASAuthorizationAppleIDCredential.user`).
    /// Nil for seeded development users.
    public var appleUserID: String?
    public var displayName: String
    /// Only present if the user chose to share it during Sign in with Apple.
    public var email: String?
    /// Shareable friend code, e.g. "BB-K4TR-9XWM". Generated once at profile creation.
    public var friendCode: String
    public var createdAt: Date

    public init(
        id: String = UUID().uuidString,
        appleUserID: String? = nil,
        displayName: String,
        email: String? = nil,
        friendCode: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.appleUserID = appleUserID
        self.displayName = displayName
        self.email = email
        self.friendCode = friendCode
        self.createdAt = createdAt
    }

    /// "Priya Sharma" → "PS"; used for avatar bubbles.
    public var initials: String {
        let parts = displayName.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first.map(String.init) }
        return letters.isEmpty ? "?" : letters.joined().uppercased()
    }
}
