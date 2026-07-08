import XCTest
#if canImport(BillBanditCore)
@testable import BillBanditCore
#else
@testable import BillBandit
#endif

/// Exercises the repository layer end to end against the mock backend —
/// the same flows the UI drives: sign in, friends, trips, invites, expenses.
final class MockBackendTests: XCTestCase {

    func makeServices() -> (backend: MockBackend, services: BackendServices) {
        MockBackend.services(seeded: true, latencyNanoseconds: 0)
    }

    // MARK: - Auth

    func testSignInCreatesProfileWithValidFriendCode() async throws {
        let (_, services) = makeServices()
        let result = try await services.auth.signIn(appleUserID: "apple-123", fullName: "Test Bandit", email: "t@example.com")
        XCTAssertTrue(result.isNewUser)
        XCTAssertEqual(result.profile.displayName, "Test Bandit")
        XCTAssertTrue(FriendCodeService.isValid(result.profile.friendCode, kind: .friend))

        // Signing in again with the same Apple id returns the same profile.
        let again = try await services.auth.signIn(appleUserID: "apple-123", fullName: nil, email: nil)
        XCTAssertFalse(again.isNewUser)
        XCTAssertEqual(again.profile.id, result.profile.id)
    }

    func testUnauthenticatedCallsFail() async {
        let (_, services) = makeServices()
        do {
            _ = try await services.trips.trips()
            XCTFail("Should require sign-in")
        } catch let error as BackendError {
            XCTAssertEqual(error, .notSignedIn)
        } catch {
            XCTFail("Wrong error type: \(error)")
        }
    }

    // MARK: - Friends

    func testAddFriendByCodeAndDuplicateIsGraceful() async throws {
        let (backend, services) = makeServices()
        _ = try await backend.signInAsSeededUser()

        // Rohit exists in the directory but is not yet a friend.
        let rohitCode = SeedData.make().directory.first { $0.id == "user-rohit" }!.friendCode
        let added = try await services.friends.addFriend(byCode: rohitCode)
        XCTAssertEqual(added.displayName, "Rohit Verma")

        // Adding again returns the same friend, not a duplicate.
        let again = try await services.friends.addFriend(byCode: rohitCode)
        XCTAssertEqual(again.id, added.id)
        let all = try await services.friends.friends()
        XCTAssertEqual(all.filter { $0.profileID == added.profileID }.count, 1)
    }

    func testAddingOwnCodeFails() async throws {
        let (backend, services) = makeServices()
        let me = try await backend.signInAsSeededUser()
        do {
            _ = try await services.friends.addFriend(byCode: me.friendCode)
            XCTFail("Own code should be rejected")
        } catch let error as BackendError {
            if case .invalidInput = error {} else { XCTFail("Wrong error: \(error)") }
        }
    }

    func testInviteCreatesPendingFriend() async throws {
        let (backend, services) = makeServices()
        _ = try await backend.signInAsSeededUser()
        let friend = try await services.friends.invite(name: "New Person", email: "np@example.com", phone: nil)
        XCTAssertEqual(friend.status, .invitedPending)
    }

    func testLookupPersonByEmail() async throws {
        let (backend, services) = makeServices()
        _ = try await backend.signInAsSeededUser()
        let found = try await services.friends.lookupPerson(emailOrPhone: "priya@example.com")
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(found.first?.displayName, "Priya Sharma")

        let missing = try await services.friends.lookupPerson(emailOrPhone: "nobody@example.com")
        XCTAssertTrue(missing.isEmpty)
    }

    // MARK: - Trips + invites

    func testCreateTripAndJoinByInviteCode() async throws {
        let (backend, services) = makeServices()
        let me = try await backend.signInAsSeededUser()

        let trip = Trip(
            name: "Test Trip",
            participants: [.currentUser(me)],
            ownerProfileID: me.id,
            inviteCode: FriendCodeService.generate(kind: .tripInvite)
        )
        let created = try await services.trips.create(trip)

        // A second user joins via the invite code.
        let other = try await services.auth.signIn(appleUserID: "apple-other", fullName: "Other One", email: nil)
        let joined = try await services.invites.joinTrip(inviteCode: created.inviteCode)
        XCTAssertEqual(joined.id, created.id)
        XCTAssertTrue(joined.participants.contains { $0.profileID == other.profile.id && $0.membership == .joined })
    }

    func testCreateInviteAddsPendingParticipant() async throws {
        let (backend, services) = makeServices()
        _ = try await backend.signInAsSeededUser()
        let invite = try await services.invites.createInvite(tripID: "trip-goa", name: "Zara", email: "z@example.com", phone: nil)
        XCTAssertEqual(invite.state, .pending)

        let trip = try await services.trips.trip(id: "trip-goa")
        let participant = trip.participant(withID: invite.participantID)
        XCTAssertEqual(participant?.membership, .pending)
        XCTAssertEqual(participant?.kind, .invited)
    }

    // MARK: - Expenses

    func testSaveAndDeleteExpenseRecomputesBalances() async throws {
        let (backend, services) = makeServices()
        _ = try await backend.signInAsSeededUser()

        let trip = try await services.trips.trip(id: "trip-goa")
        let before = try SettlementEngine.summarize(trip: trip, expenses: try await services.expenses.expenses(tripID: trip.id))

        let expense = TestFactory.expense(
            tripID: trip.id,
            minorUnits: 10_000,
            paidBy: trip.participants[0].id,
            included: trip.participants.prefix(2).map(\.id)
        )
        _ = try await services.expenses.save(expense)

        let mid = try SettlementEngine.summarize(trip: trip, expenses: try await services.expenses.expenses(tripID: trip.id))
        XCTAssertEqual(mid.totalSpend, before.totalSpend + 10_000)

        try await services.expenses.delete(expenseID: expense.id, tripID: trip.id)
        let after = try SettlementEngine.summarize(trip: trip, expenses: try await services.expenses.expenses(tripID: trip.id))
        XCTAssertEqual(after.totalSpend, before.totalSpend)
    }

    func testFinalizedTripRejectsExpenseChanges() async throws {
        let (backend, services) = makeServices()
        _ = try await backend.signInAsSeededUser()

        // trip-manali is seeded as finalized.
        let expense = TestFactory.expense(tripID: "trip-manali", minorUnits: 1000, paidBy: "pm-me", included: ["pm-me"])
        do {
            _ = try await services.expenses.save(expense)
            XCTFail("Finalized trip must reject saves")
        } catch let error as BackendError {
            if case .permissionDenied = error {} else { XCTFail("Wrong error: \(error)") }
        }

        // Reopen → save works → refinalize.
        var trip = try await services.trips.trip(id: "trip-manali")
        trip.status = .active
        _ = try await services.trips.update(trip)
        _ = try await services.expenses.save(expense)
        trip.status = .finalized
        _ = try await services.trips.update(trip)
    }

    func testInjectedSaveFailureSurfaces() async throws {
        let (backend, services) = makeServices()
        _ = try await backend.signInAsSeededUser()
        await backend.setFailNextSave(.network("Simulated outage."))

        let expense = TestFactory.expense(tripID: "trip-goa", minorUnits: 1000, paidBy: "p-me", included: ["p-me"])
        do {
            _ = try await services.expenses.save(expense)
            XCTFail("Injected failure should throw")
        } catch let error as BackendError {
            XCTAssertEqual(error, .network("Simulated outage."))
        }

        // Failure is one-shot; the retry succeeds.
        _ = try await services.expenses.save(expense)
    }

    func testDeleteTripCascadesExpenses() async throws {
        let (backend, services) = makeServices()
        _ = try await backend.signInAsSeededUser()
        try await services.trips.delete(tripID: "trip-goa")
        let orphaned = try await services.expenses.expenses(tripID: "trip-goa")
        XCTAssertTrue(orphaned.isEmpty)
        do {
            _ = try await services.trips.trip(id: "trip-goa")
            XCTFail("Deleted trip should be gone")
        } catch {}
    }

    // MARK: - Seeded data sanity

    func testSeededTripsBalanceToZero() async throws {
        let (backend, services) = makeServices()
        _ = try await backend.signInAsSeededUser()
        for trip in try await services.trips.trips() {
            let expenses = try await services.expenses.expenses(tripID: trip.id)
            let summary = try SettlementEngine.summarize(trip: trip, expenses: expenses)
            XCTAssertEqual(summary.balances.map(\.net).reduce(0, +), 0, trip.name)
        }
    }
}
