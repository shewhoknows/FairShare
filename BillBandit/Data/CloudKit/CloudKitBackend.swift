#if canImport(CloudKit)
import Foundation
import CloudKit

/// CloudKit-backed implementation of every repository protocol.
///
/// Storage model (see docs/BACKEND_SETUP.md for the schema and required
/// indexes):
///  * Record types: `Profile`, `FriendEdge`, `Trip`, `Expense`, `Invite`.
///  * Each record's `recordName` equals the domain model's `id`.
///  * The full domain model is stored as JSON in a `payload` field; a small
///    set of queryable fields (`appleUserID`, `friendCode`, `inviteCode`,
///    `tripID`, `ownerID`, `memberIDs`, `email`) are duplicated for queries.
///    This keeps CKRecord↔model mapping trivial and hard to get wrong.
///
/// MVP scope decision: records live in the PUBLIC database, with app-level
/// ownership fields. That makes shared trips work day one with zero share
/// acceptance UX. The documented follow-up is moving trips to the private
/// database + CKShare for real record-level access control.
public final class CloudKitBackend: @unchecked Sendable {

    public static let defaultContainerID = "iCloud.app.billbandit"

    let container: CKContainer
    let database: CKDatabase
    let keychain: KeychainStore
    static let appleUserIDKey = "appleUserID"
    static let profileIDKey = "profileID"

    public init(containerID: String = CloudKitBackend.defaultContainerID, keychain: KeychainStore = KeychainStore()) {
        self.container = CKContainer(identifier: containerID)
        self.database = container.publicCloudDatabase
        self.keychain = keychain
    }

    public func services() -> BackendServices {
        BackendServices(auth: self, friends: self, trips: self, expenses: self, invites: self)
    }

    // MARK: - JSON payload helpers

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    func makeRecord<Model: Codable & Identifiable<String>>(
        type: String,
        from model: Model,
        existing: CKRecord? = nil,
        queryableFields: [String: CKRecordValue?] = [:]
    ) throws -> CKRecord {
        let record = existing ?? CKRecord(
            recordType: type,
            recordID: CKRecord.ID(recordName: model.id)
        )
        let data = try Self.encoder.encode(model)
        record["payload"] = String(decoding: data, as: UTF8.self) as CKRecordValue
        for (key, value) in queryableFields {
            record[key] = value
        }
        return record
    }

    func model<Model: Codable>(_ type: Model.Type, from record: CKRecord) throws -> Model {
        guard let payload = record["payload"] as? String else {
            throw BackendError.notFound("record payload")
        }
        return try Self.decoder.decode(Model.self, from: Data(payload.utf8))
    }

    // MARK: - Fetch/query helpers

    func fetchRecord(id: String) async throws -> CKRecord? {
        do {
            return try await database.record(for: CKRecord.ID(recordName: id))
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        } catch {
            throw Self.mapped(error)
        }
    }

    func queryRecords(type: String, predicate: NSPredicate, limit: Int = 100) async throws -> [CKRecord] {
        do {
            let query = CKQuery(recordType: type, predicate: predicate)
            let (results, _) = try await database.records(matching: query, inZoneWith: nil, desiredKeys: nil, resultsLimit: limit)
            return results.compactMap { try? $0.1.get() }
        } catch {
            throw Self.mapped(error)
        }
    }

    @discardableResult
    func saveRecord(_ record: CKRecord) async throws -> CKRecord {
        do {
            return try await database.save(record)
        } catch {
            throw Self.mapped(error)
        }
    }

    func deleteRecord(id: String) async throws {
        do {
            _ = try await database.deleteRecord(withID: CKRecord.ID(recordName: id))
        } catch let error as CKError where error.code == .unknownItem {
            // Already gone: deleting is idempotent.
        } catch {
            throw Self.mapped(error)
        }
    }

    static func mapped(_ error: Error) -> BackendError {
        guard let ckError = error as? CKError else {
            return .network(error.localizedDescription)
        }
        switch ckError.code {
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy:
            return .network("Check your connection and try again.")
        case .notAuthenticated:
            return .notSignedIn
        case .serverRecordChanged:
            return .conflict("Pull to refresh and try again.")
        case .permissionFailure:
            return .permissionDenied("Your iCloud account can't modify this record.")
        case .unknownItem:
            return .notFound("record")
        default:
            return .network(ckError.localizedDescription)
        }
    }

    // MARK: - Current profile

    func currentProfileID() -> String? {
        keychain.string(forKey: Self.profileIDKey)
    }

    func requireProfile() async throws -> UserProfile {
        guard let profileID = currentProfileID(),
              let record = try await fetchRecord(id: profileID)
        else { throw BackendError.notSignedIn }
        return try model(UserProfile.self, from: record)
    }
}

// MARK: - AuthRepository

extension CloudKitBackend: AuthRepository {

    public func restoreSession() async throws -> UserProfile? {
        guard let profileID = currentProfileID() else { return nil }
        guard let record = try await fetchRecord(id: profileID) else { return nil }
        return try model(UserProfile.self, from: record)
    }

    public func signIn(appleUserID: String, fullName: String?, email: String?) async throws -> SignInResult {
        // Find an existing profile for this Apple identity…
        let existing = try await queryRecords(
            type: "Profile",
            predicate: NSPredicate(format: "appleUserID == %@", appleUserID),
            limit: 1
        )
        if let record = existing.first {
            let profile = try model(UserProfile.self, from: record)
            keychain.set(appleUserID, forKey: Self.appleUserIDKey)
            keychain.set(profile.id, forKey: Self.profileIDKey)
            return SignInResult(profile: profile, isNewUser: false)
        }

        // …or create one, with a fresh friend code.
        let profile = UserProfile(
            appleUserID: appleUserID,
            displayName: fullName?.isEmpty == false ? fullName! : "New Bandit",
            email: email,
            friendCode: FriendCodeService.generate(kind: .friend)
        )
        let record = try makeRecord(
            type: "Profile",
            from: profile,
            queryableFields: [
                "appleUserID": appleUserID as CKRecordValue,
                "friendCode": profile.friendCode as CKRecordValue,
                "email": (profile.email ?? "") as CKRecordValue,
            ]
        )
        try await saveRecord(record)
        keychain.set(appleUserID, forKey: Self.appleUserIDKey)
        keychain.set(profile.id, forKey: Self.profileIDKey)
        return SignInResult(profile: profile, isNewUser: true)
    }

    public func updateDisplayName(_ name: String) async throws -> UserProfile {
        var profile = try await requireProfile()
        profile.displayName = name
        guard let existing = try await fetchRecord(id: profile.id) else {
            throw BackendError.notFound("profile")
        }
        let record = try makeRecord(type: "Profile", from: profile, existing: existing)
        try await saveRecord(record)
        return profile
    }

    public func signOut() async throws {
        keychain.remove(forKey: Self.appleUserIDKey)
        keychain.remove(forKey: Self.profileIDKey)
    }
}

// MARK: - FriendsRepository

extension CloudKitBackend: FriendsRepository {

    public func friends() async throws -> [Friend] {
        let me = try await requireProfile()
        let records = try await queryRecords(
            type: "FriendEdge",
            predicate: NSPredicate(format: "ownerID == %@", me.id)
        )
        return try records.map { try model(Friend.self, from: $0) }
            .filter { $0.status != .inactive }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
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
        _ = try await requireProfile()
        let needle = emailOrPhone.trimmingCharacters(in: .whitespaces).lowercased()
        guard needle.contains("@") else {
            throw BackendError.notSupported(
                "Phone number lookup isn't available yet — search by email, or share your friend code instead."
            )
        }
        let records = try await queryRecords(
            type: "Profile",
            predicate: NSPredicate(format: "email == %@", needle),
            limit: 10
        )
        return try records.map { record in
            let profile = try model(UserProfile.self, from: record)
            return Friend(
                profileID: profile.id,
                displayName: profile.displayName,
                email: profile.email,
                friendCode: profile.friendCode
            )
        }
    }

    public func addFriend(byCode code: String) async throws -> Friend {
        let me = try await requireProfile()
        guard case .success(let parsed) = FriendCodeService.parse(code), parsed.kind == .friend else {
            throw BackendError.invalidInput("That's not a valid friend code. Codes look like BB-K4TR-9XWM.")
        }
        let records = try await queryRecords(
            type: "Profile",
            predicate: NSPredicate(format: "friendCode == %@", parsed.code),
            limit: 1
        )
        guard let record = records.first else {
            throw BackendError.notFound("person with that friend code")
        }
        let profile = try model(UserProfile.self, from: record)
        guard profile.id != me.id else {
            throw BackendError.invalidInput("That's your own code — you're already friends with yourself.")
        }
        if let existing = try await friends().first(where: { $0.profileID == profile.id }) {
            return existing
        }
        let friend = Friend(
            profileID: profile.id,
            displayName: profile.displayName,
            email: profile.email,
            friendCode: profile.friendCode
        )
        let edge = try makeRecord(
            type: "FriendEdge",
            from: friend,
            queryableFields: ["ownerID": me.id as CKRecordValue]
        )
        try await saveRecord(edge)
        return friend
    }

    public func invite(name: String, email: String?, phone: String?) async throws -> Friend {
        let me = try await requireProfile()
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            throw BackendError.invalidInput("Give your friend a name so you can spot them on receipts.")
        }
        let friend = Friend(displayName: trimmed, email: email, phone: phone, status: .invitedPending)
        let edge = try makeRecord(
            type: "FriendEdge",
            from: friend,
            queryableFields: ["ownerID": me.id as CKRecordValue]
        )
        try await saveRecord(edge)
        return friend
    }

    public func removeFriend(id: String) async throws {
        guard let existing = try await fetchRecord(id: id) else { return }
        var friend = try model(Friend.self, from: existing)
        friend.status = .inactive
        let record = try makeRecord(type: "FriendEdge", from: friend, existing: existing)
        try await saveRecord(record)
    }
}

// MARK: - TripRepository

extension CloudKitBackend: TripRepository {

    func tripQueryableFields(_ trip: Trip) -> [String: CKRecordValue?] {
        let memberIDs = trip.participants.compactMap(\.profileID)
        return [
            "ownerID": trip.ownerProfileID as CKRecordValue,
            "inviteCode": trip.inviteCode as CKRecordValue,
            "memberIDs": memberIDs as CKRecordValue,
        ]
    }

    public func trips() async throws -> [Trip] {
        let me = try await requireProfile()
        let records = try await queryRecords(
            type: "Trip",
            predicate: NSPredicate(format: "memberIDs CONTAINS %@", me.id)
        )
        return try records.map { try model(Trip.self, from: $0) }
            .sorted { $0.startDate > $1.startDate }
    }

    public func trip(id: String) async throws -> Trip {
        guard let record = try await fetchRecord(id: id) else {
            throw BackendError.notFound("trip")
        }
        return try model(Trip.self, from: record)
    }

    public func create(_ trip: Trip) async throws -> Trip {
        _ = try await requireProfile()
        var stored = trip
        stored.updatedAt = Date()
        let record = try makeRecord(type: "Trip", from: stored, queryableFields: tripQueryableFields(stored))
        try await saveRecord(record)
        return stored
    }

    public func update(_ trip: Trip) async throws -> Trip {
        guard let existing = try await fetchRecord(id: trip.id) else {
            throw BackendError.notFound("trip")
        }
        var stored = trip
        stored.updatedAt = Date()
        let record = try makeRecord(type: "Trip", from: stored, existing: existing, queryableFields: tripQueryableFields(stored))
        try await saveRecord(record)
        return stored
    }

    public func delete(tripID: String) async throws {
        let expenseRecords = try await queryRecords(
            type: "Expense",
            predicate: NSPredicate(format: "tripID == %@", tripID)
        )
        for record in expenseRecords {
            try await deleteRecord(id: record.recordID.recordName)
        }
        try await deleteRecord(id: tripID)
    }
}

// MARK: - ExpenseRepository

extension CloudKitBackend: ExpenseRepository {

    public func expenses(tripID: String) async throws -> [Expense] {
        let records = try await queryRecords(
            type: "Expense",
            predicate: NSPredicate(format: "tripID == %@", tripID),
            limit: 400
        )
        return try records.map { try model(Expense.self, from: $0) }
            .sorted { $0.date > $1.date }
    }

    public func save(_ expense: Expense) async throws -> Expense {
        let trip = try await self.trip(id: expense.tripID)
        guard !trip.isFinalized else {
            throw BackendError.permissionDenied("This trip is finalized. Reopen it to add or edit expenses.")
        }
        var stored = expense
        stored.updatedAt = Date()
        let existing = try await fetchRecord(id: stored.id)
        let record = try makeRecord(
            type: "Expense",
            from: stored,
            existing: existing,
            queryableFields: ["tripID": stored.tripID as CKRecordValue]
        )
        try await saveRecord(record)
        return stored
    }

    public func delete(expenseID: String, tripID: String) async throws {
        let trip = try await self.trip(id: tripID)
        guard !trip.isFinalized else {
            throw BackendError.permissionDenied("This trip is finalized. Reopen it to remove expenses.")
        }
        try await deleteRecord(id: expenseID)
    }
}

// MARK: - InviteRepository

extension CloudKitBackend: InviteRepository {

    public func createInvite(tripID: String, name: String, email: String?, phone: String?) async throws -> TripInvite {
        var trip = try await self.trip(id: tripID)
        let participant = TripParticipant.invited(named: name, email: email)
        trip.participants.append(participant)
        trip = try await update(trip)

        let invite = TripInvite(
            tripID: tripID,
            invitedName: name,
            invitedEmail: email,
            invitedPhone: phone,
            participantID: participant.id
        )
        let record = try makeRecord(
            type: "Invite",
            from: invite,
            queryableFields: ["tripID": tripID as CKRecordValue]
        )
        try await saveRecord(record)
        return invite
    }

    public func invites(tripID: String) async throws -> [TripInvite] {
        let records = try await queryRecords(
            type: "Invite",
            predicate: NSPredicate(format: "tripID == %@", tripID)
        )
        return try records.map { try model(TripInvite.self, from: $0) }
            .sorted { $0.createdAt < $1.createdAt }
    }

    public func joinTrip(inviteCode: String) async throws -> Trip {
        let me = try await requireProfile()
        guard case .success(let parsed) = FriendCodeService.parse(inviteCode), parsed.kind == .tripInvite else {
            throw BackendError.invalidInput("That's not a valid trip code. Trip codes look like TR-7GKX-Q2NM.")
        }
        let records = try await queryRecords(
            type: "Trip",
            predicate: NSPredicate(format: "inviteCode == %@", parsed.code),
            limit: 1
        )
        guard let record = records.first else {
            throw BackendError.notFound("trip for that invite code")
        }
        var trip = try model(Trip.self, from: record)

        if let index = trip.participants.firstIndex(where: { $0.profileID == me.id }) {
            if trip.participants[index].membership == .joined { return trip }
            trip.participants[index].membership = .joined
        } else {
            var participant = TripParticipant.currentUser(me)
            participant.kind = .friend
            trip.participants.append(participant)
        }
        return try await update(trip)
    }
}
#endif
