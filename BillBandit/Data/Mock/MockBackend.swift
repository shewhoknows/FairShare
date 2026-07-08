import Foundation

/// In-memory backend used for previews, tests, and development mode.
///
/// It is deliberately honest about being fake: it lives behind the same
/// protocols as the real backend, simulates latency, and can inject
/// failures — but it is never wired up in a production (CloudKit) build.
public actor MockBackend {

    public struct Configuration: Sendable {
        /// Artificial latency to exercise loading states. Zero in tests.
        public var latencyNanoseconds: UInt64
        /// When set, every mutating call fails with this error (for testing
        /// failed-save handling).
        public var failNextSaveWith: BackendError?

        public init(latencyNanoseconds: UInt64 = 250_000_000) {
            self.latencyNanoseconds = latencyNanoseconds
            self.failNextSaveWith = nil
        }
    }

    var configuration: Configuration
    var currentProfile: UserProfile?
    var profilesByAppleID: [String: UserProfile] = [:]
    /// All known profiles by friend code — stands in for the backend's
    /// user directory.
    var profilesByFriendCode: [String: UserProfile] = [:]
    var friendsList: [Friend] = []
    var tripsByID: [String: Trip] = [:]
    var expensesByID: [String: Expense] = [:]
    var invitesByID: [String: TripInvite] = [:]

    public init(configuration: Configuration = Configuration(), seeded: Bool) {
        self.configuration = configuration
        if seeded {
            let seed = SeedData.make()
            currentProfile = nil
            profilesByFriendCode = Dictionary(
                uniqueKeysWithValues: seed.directory.map { ($0.friendCode, $0) }
            )
            friendsList = seed.friends
            tripsByID = Dictionary(uniqueKeysWithValues: seed.trips.map { ($0.id, $0) })
            expensesByID = Dictionary(uniqueKeysWithValues: seed.expenses.map { ($0.id, $0) })
        }
    }

    // MARK: - Helpers

    func simulateWork() async throws {
        if configuration.latencyNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: configuration.latencyNanoseconds)
        }
    }

    func consumeInjectedFailure() throws {
        if let error = configuration.failNextSaveWith {
            configuration.failNextSaveWith = nil
            throw error
        }
    }

    public func setFailNextSave(_ error: BackendError?) {
        configuration.failNextSaveWith = error
    }

    func requireProfile() throws -> UserProfile {
        guard let profile = currentProfile else { throw BackendError.notSignedIn }
        return profile
    }

    // MARK: - Auth

    public func restoreSession() async throws -> UserProfile? {
        try await simulateWork()
        return currentProfile
    }

    public func signIn(appleUserID: String, fullName: String?, email: String?) async throws -> SignInResult {
        try await simulateWork()
        if let existing = profilesByAppleID[appleUserID] {
            currentProfile = existing
            return SignInResult(profile: existing, isNewUser: false)
        }
        let profile = UserProfile(
            appleUserID: appleUserID,
            displayName: fullName?.isEmpty == false ? fullName! : "New Bandit",
            email: email,
            friendCode: FriendCodeService.generate(kind: .friend)
        )
        profilesByAppleID[appleUserID] = profile
        profilesByFriendCode[profile.friendCode] = profile
        currentProfile = profile
        return SignInResult(profile: profile, isNewUser: true)
    }

    /// Development mode: sign in as the seeded local user without Apple.
    public func signInAsSeededUser() async throws -> UserProfile {
        try await simulateWork()
        let profile = SeedData.currentUser
        currentProfile = profile
        profilesByFriendCode[profile.friendCode] = profile
        return profile
    }

    public func updateDisplayName(_ name: String) async throws -> UserProfile {
        try await simulateWork()
        try consumeInjectedFailure()
        var profile = try requireProfile()
        profile.displayName = name
        currentProfile = profile
        profilesByFriendCode[profile.friendCode] = profile
        if let appleID = profile.appleUserID { profilesByAppleID[appleID] = profile }
        return profile
    }

    public func signOut() async throws {
        currentProfile = nil
    }

    // MARK: - Friends

    public func friends() async throws -> [Friend] {
        try await simulateWork()
        _ = try requireProfile()
        return friendsList.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    public func searchFriends(matching query: String) async throws -> [Friend] {
        let all = try await friends()
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return all }
        return all.filter {
            $0.displayName.localizedCaseInsensitiveContains(trimmed)
                || ($0.email?.localizedCaseInsensitiveContains(trimmed) ?? false)
        }
    }

    public func lookupPerson(emailOrPhone: String) async throws -> [Friend] {
        try await simulateWork()
        _ = try requireProfile()
        // The mock directory supports exact email lookup so the flow can be
        // exercised end to end in development.
        let needle = emailOrPhone.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return [] }
        return profilesByFriendCode.values
            .filter { ($0.email?.lowercased() == needle) }
            .map { profile in
                Friend(
                    profileID: profile.id,
                    displayName: profile.displayName,
                    email: profile.email,
                    friendCode: profile.friendCode
                )
            }
    }

    public func addFriend(byCode code: String) async throws -> Friend {
        try await simulateWork()
        try consumeInjectedFailure()
        let me = try requireProfile()

        guard case .success(let parsed) = FriendCodeService.parse(code), parsed.kind == .friend else {
            throw BackendError.invalidInput("That's not a valid friend code. Codes look like BB-K4TR-9XWM.")
        }
        guard let profile = profilesByFriendCode[parsed.code] else {
            throw BackendError.notFound("person with that friend code")
        }
        guard profile.id != me.id else {
            throw BackendError.invalidInput("That's your own code — you're already friends with yourself.")
        }
        if let existing = friendsList.first(where: { $0.profileID == profile.id }) {
            return existing // duplicate add is graceful, not an error
        }
        let friend = Friend(
            profileID: profile.id,
            displayName: profile.displayName,
            email: profile.email,
            friendCode: profile.friendCode
        )
        friendsList.append(friend)
        return friend
    }

    public func invite(name: String, email: String?, phone: String?) async throws -> Friend {
        try await simulateWork()
        try consumeInjectedFailure()
        _ = try requireProfile()
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            throw BackendError.invalidInput("Give your friend a name so you can spot them on receipts.")
        }
        if let email, let existing = friendsList.first(where: { $0.email == email }) {
            return existing
        }
        let friend = Friend(
            displayName: trimmed,
            email: email,
            phone: phone,
            status: .invitedPending
        )
        friendsList.append(friend)
        return friend
    }

    public func removeFriend(id: String) async throws {
        try await simulateWork()
        try consumeInjectedFailure()
        _ = try requireProfile()
        // Soft removal: keep the record as inactive so history stays intact.
        if let index = friendsList.firstIndex(where: { $0.id == id }) {
            friendsList[index].status = .inactive
        }
    }

    // MARK: - Trips

    public func trips() async throws -> [Trip] {
        try await simulateWork()
        _ = try requireProfile()
        return tripsByID.values.sorted { $0.startDate > $1.startDate }
    }

    public func trip(id: String) async throws -> Trip {
        try await simulateWork()
        guard let trip = tripsByID[id] else { throw BackendError.notFound("trip") }
        return trip
    }

    public func create(_ trip: Trip) async throws -> Trip {
        try await simulateWork()
        try consumeInjectedFailure()
        _ = try requireProfile()
        var stored = trip
        stored.updatedAt = Date()
        tripsByID[stored.id] = stored
        return stored
    }

    public func update(_ trip: Trip) async throws -> Trip {
        try await simulateWork()
        try consumeInjectedFailure()
        guard tripsByID[trip.id] != nil else { throw BackendError.notFound("trip") }
        var stored = trip
        stored.updatedAt = Date()
        tripsByID[stored.id] = stored
        return stored
    }

    public func delete(tripID: String) async throws {
        try await simulateWork()
        try consumeInjectedFailure()
        tripsByID.removeValue(forKey: tripID)
        expensesByID = expensesByID.filter { $0.value.tripID != tripID }
        invitesByID = invitesByID.filter { $0.value.tripID != tripID }
    }

    // MARK: - Expenses

    public func expenses(tripID: String) async throws -> [Expense] {
        try await simulateWork()
        return expensesByID.values
            .filter { $0.tripID == tripID }
            .sorted { $0.date > $1.date }
    }

    public func save(_ expense: Expense) async throws -> Expense {
        try await simulateWork()
        try consumeInjectedFailure()
        guard let trip = tripsByID[expense.tripID] else { throw BackendError.notFound("trip") }
        guard !trip.isFinalized else {
            throw BackendError.permissionDenied("This trip is finalized. Reopen it to add or edit expenses.")
        }
        var stored = expense
        stored.updatedAt = Date()
        expensesByID[stored.id] = stored
        return stored
    }

    public func delete(expenseID: String, tripID: String) async throws {
        try await simulateWork()
        try consumeInjectedFailure()
        if let trip = tripsByID[tripID], trip.isFinalized {
            throw BackendError.permissionDenied("This trip is finalized. Reopen it to remove expenses.")
        }
        expensesByID.removeValue(forKey: expenseID)
    }

    // MARK: - Invites

    public func createInvite(tripID: String, name: String, email: String?, phone: String?) async throws -> TripInvite {
        try await simulateWork()
        try consumeInjectedFailure()
        guard var trip = tripsByID[tripID] else { throw BackendError.notFound("trip") }

        let participant = TripParticipant.invited(named: name, email: email)
        trip.participants.append(participant)
        trip.updatedAt = Date()
        tripsByID[trip.id] = trip

        let invite = TripInvite(
            tripID: tripID,
            invitedName: name,
            invitedEmail: email,
            invitedPhone: phone,
            participantID: participant.id
        )
        invitesByID[invite.id] = invite
        return invite
    }

    public func invites(tripID: String) async throws -> [TripInvite] {
        try await simulateWork()
        return invitesByID.values
            .filter { $0.tripID == tripID }
            .sorted { $0.createdAt < $1.createdAt }
    }

    public func joinTrip(inviteCode: String) async throws -> Trip {
        try await simulateWork()
        try consumeInjectedFailure()
        let me = try requireProfile()

        guard case .success(let parsed) = FriendCodeService.parse(inviteCode), parsed.kind == .tripInvite else {
            throw BackendError.invalidInput("That's not a valid trip code. Trip codes look like TR-7GKX-Q2NM.")
        }
        guard var trip = tripsByID.values.first(where: { $0.inviteCode == parsed.code }) else {
            throw BackendError.notFound("trip for that invite code")
        }
        if let existing = trip.participants.first(where: { $0.profileID == me.id }) {
            // Already on the trip: re-joining is graceful.
            if existing.membership == .joined { return trip }
        }
        if let index = trip.participants.firstIndex(where: { $0.profileID == me.id }) {
            trip.participants[index].membership = .joined
        } else {
            var participant = TripParticipant.currentUser(me)
            participant.kind = .friend // from the owner's perspective
            trip.participants.append(participant)
        }
        trip.updatedAt = Date()
        tripsByID[trip.id] = trip
        return trip
    }
}

// MARK: - Repository adapters

/// Thin structs that expose the actor through the repository protocols, so
/// the rest of the app never knows it is talking to a mock.
public struct MockAuthRepository: AuthRepository {
    let backend: MockBackend
    public init(backend: MockBackend) { self.backend = backend }

    public func restoreSession() async throws -> UserProfile? { try await backend.restoreSession() }
    public func signIn(appleUserID: String, fullName: String?, email: String?) async throws -> SignInResult {
        try await backend.signIn(appleUserID: appleUserID, fullName: fullName, email: email)
    }
    public func updateDisplayName(_ name: String) async throws -> UserProfile {
        try await backend.updateDisplayName(name)
    }
    public func signOut() async throws { try await backend.signOut() }
}

public struct MockFriendsRepository: FriendsRepository {
    let backend: MockBackend
    public init(backend: MockBackend) { self.backend = backend }

    public func friends() async throws -> [Friend] { try await backend.friends() }
    public func searchFriends(matching query: String) async throws -> [Friend] {
        try await backend.searchFriends(matching: query)
    }
    public func lookupPerson(emailOrPhone: String) async throws -> [Friend] {
        try await backend.lookupPerson(emailOrPhone: emailOrPhone)
    }
    public func addFriend(byCode code: String) async throws -> Friend {
        try await backend.addFriend(byCode: code)
    }
    public func invite(name: String, email: String?, phone: String?) async throws -> Friend {
        try await backend.invite(name: name, email: email, phone: phone)
    }
    public func removeFriend(id: String) async throws { try await backend.removeFriend(id: id) }
}

public struct MockTripRepository: TripRepository {
    let backend: MockBackend
    public init(backend: MockBackend) { self.backend = backend }

    public func trips() async throws -> [Trip] { try await backend.trips() }
    public func trip(id: String) async throws -> Trip { try await backend.trip(id: id) }
    public func create(_ trip: Trip) async throws -> Trip { try await backend.create(trip) }
    public func update(_ trip: Trip) async throws -> Trip { try await backend.update(trip) }
    public func delete(tripID: String) async throws { try await backend.delete(tripID: tripID) }
}

public struct MockExpenseRepository: ExpenseRepository {
    let backend: MockBackend
    public init(backend: MockBackend) { self.backend = backend }

    public func expenses(tripID: String) async throws -> [Expense] { try await backend.expenses(tripID: tripID) }
    public func save(_ expense: Expense) async throws -> Expense { try await backend.save(expense) }
    public func delete(expenseID: String, tripID: String) async throws {
        try await backend.delete(expenseID: expenseID, tripID: tripID)
    }
}

public struct MockInviteRepository: InviteRepository {
    let backend: MockBackend
    public init(backend: MockBackend) { self.backend = backend }

    public func createInvite(tripID: String, name: String, email: String?, phone: String?) async throws -> TripInvite {
        try await backend.createInvite(tripID: tripID, name: name, email: email, phone: phone)
    }
    public func invites(tripID: String) async throws -> [TripInvite] { try await backend.invites(tripID: tripID) }
    public func joinTrip(inviteCode: String) async throws -> Trip { try await backend.joinTrip(inviteCode: inviteCode) }
}

public extension MockBackend {
    /// One-call bundle for previews and development mode.
    static func services(seeded: Bool, latencyNanoseconds: UInt64 = 250_000_000) -> (backend: MockBackend, services: BackendServices) {
        var config = Configuration(latencyNanoseconds: latencyNanoseconds)
        config.failNextSaveWith = nil
        let backend = MockBackend(configuration: config, seeded: seeded)
        let services = BackendServices(
            auth: MockAuthRepository(backend: backend),
            friends: MockFriendsRepository(backend: backend),
            trips: MockTripRepository(backend: backend),
            expenses: MockExpenseRepository(backend: backend),
            invites: MockInviteRepository(backend: backend)
        )
        return (backend, services)
    }
}
