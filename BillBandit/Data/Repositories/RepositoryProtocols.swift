import Foundation

/// The seams between the app and whatever stores its data.
///
/// Production wires these to `CloudKitBackend`; previews, tests and
/// development mode wire them to `MockBackend`. Views and view models only
/// ever see these protocols.

// MARK: - Auth

public struct SignInResult: Sendable {
    public let profile: UserProfile
    public let isNewUser: Bool

    public init(profile: UserProfile, isNewUser: Bool) {
        self.profile = profile
        self.isNewUser = isNewUser
    }
}

public protocol AuthRepository: Sendable {
    /// Restores an existing session, if any (keychain-stored Apple user id →
    /// backend profile).
    func restoreSession() async throws -> UserProfile?

    /// Completes Sign in with Apple: finds or creates the backend profile
    /// for this Apple user id.
    func signIn(appleUserID: String, fullName: String?, email: String?) async throws -> SignInResult

    func updateDisplayName(_ name: String) async throws -> UserProfile

    func signOut() async throws
}

// MARK: - Friends

public protocol FriendsRepository: Sendable {
    func friends() async throws -> [Friend]

    /// Local search over the user's saved friends.
    func searchFriends(matching query: String) async throws -> [Friend]

    /// Backend-wide people lookup by email or phone. Implementations that
    /// cannot support this yet must throw `BackendError.notSupported` with an
    /// honest message — the UI shows it as a real limitation, never a fake
    /// empty result.
    func lookupPerson(emailOrPhone: String) async throws -> [Friend]

    /// Adds a friend by their friend code (BB-…). Fails with a friendly
    /// error if the code belongs to nobody.
    func addFriend(byCode code: String) async throws -> Friend

    /// Records an invited person (email/phone/contact) as a pending friend.
    func invite(name: String, email: String?, phone: String?) async throws -> Friend

    func removeFriend(id: String) async throws
}

// MARK: - Trips

public protocol TripRepository: Sendable {
    func trips() async throws -> [Trip]
    func trip(id: String) async throws -> Trip
    func create(_ trip: Trip) async throws -> Trip
    func update(_ trip: Trip) async throws -> Trip
    func delete(tripID: String) async throws
}

// MARK: - Expenses

public protocol ExpenseRepository: Sendable {
    func expenses(tripID: String) async throws -> [Expense]
    func save(_ expense: Expense) async throws -> Expense
    func delete(expenseID: String, tripID: String) async throws
}

// MARK: - Invites

public protocol InviteRepository: Sendable {
    /// Creates (or returns the existing) pending invite for a person on a trip.
    func createInvite(tripID: String, name: String, email: String?, phone: String?) async throws -> TripInvite

    func invites(tripID: String) async throws -> [TripInvite]

    /// Joins the current user to the trip behind an invite code (from a link,
    /// a pasted code, or a scan). Returns the joined trip.
    func joinTrip(inviteCode: String) async throws -> Trip
}

/// One bundle of everything, so the app environment can swap backends whole.
public struct BackendServices: Sendable {
    public let auth: AuthRepository
    public let friends: FriendsRepository
    public let trips: TripRepository
    public let expenses: ExpenseRepository
    public let invites: InviteRepository

    public init(
        auth: AuthRepository,
        friends: FriendsRepository,
        trips: TripRepository,
        expenses: ExpenseRepository,
        invites: InviteRepository
    ) {
        self.auth = auth
        self.friends = friends
        self.trips = trips
        self.expenses = expenses
        self.invites = invites
    }
}
