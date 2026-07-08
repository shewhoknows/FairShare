import Foundation

/// Deterministic sample data for previews, tests and development mode.
/// Codes are generated with a fixed-seed RNG so they are valid (checksummed)
/// AND stable across launches — previews don't flicker, tests don't flake.
public enum SeedData {

    /// SplitMix64 — tiny, deterministic, good enough for sample data.
    struct SeededRNG: RandomNumberGenerator {
        var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    static func code(_ kind: FriendCodeService.CodeKind, seed: UInt64) -> String {
        var rng = SeededRNG(seed: seed)
        return FriendCodeService.generate(kind: kind, randomness: &rng)
    }

    // MARK: - The development-mode user

    public static let currentUser = UserProfile(
        id: "user-me",
        appleUserID: nil,
        displayName: "Dev Bandit",
        email: "dev@billbandit.app",
        friendCode: code(.friend, seed: 1)
    )

    public struct Bundle: Sendable {
        public let directory: [UserProfile]
        public let friends: [Friend]
        public let trips: [Trip]
        public let expenses: [Expense]
    }

    public static func make(now: Date = Date()) -> Bundle {
        let calendar = Calendar.current
        func daysAgo(_ days: Int) -> Date {
            calendar.date(byAdding: .day, value: -days, to: now) ?? now
        }

        // Directory: people who "exist on the backend" and can be found by
        // friend code or email lookup in development mode.
        let priya = UserProfile(id: "user-priya", displayName: "Priya Sharma", email: "priya@example.com", friendCode: code(.friend, seed: 2))
        let arjun = UserProfile(id: "user-arjun", displayName: "Arjun Mehta", email: "arjun@example.com", friendCode: code(.friend, seed: 3))
        let sara = UserProfile(id: "user-sara", displayName: "Sara Khan", email: "sara@example.com", friendCode: code(.friend, seed: 4))
        let rohit = UserProfile(id: "user-rohit", displayName: "Rohit Verma", email: "rohit@example.com", friendCode: code(.friend, seed: 5))

        let friendPriya = Friend(id: "friend-priya", profileID: priya.id, displayName: priya.displayName, email: priya.email, friendCode: priya.friendCode)
        let friendArjun = Friend(id: "friend-arjun", profileID: arjun.id, displayName: arjun.displayName, email: arjun.email, friendCode: arjun.friendCode)
        let friendSara = Friend(id: "friend-sara", profileID: sara.id, displayName: sara.displayName, email: sara.email, friendCode: sara.friendCode)
        let pendingNikhil = Friend(id: "friend-nikhil", displayName: "Nikhil Rao", email: "nikhil@example.com", status: .invitedPending)

        // Trip 1: Goa — active, with a realistic pile of expenses.
        let me = TripParticipant(id: "p-me", kind: .currentUser, profileID: currentUser.id, displayName: currentUser.displayName)
        let pPriya = TripParticipant(id: "p-priya", kind: .friend, profileID: priya.id, friendID: friendPriya.id, displayName: "Priya")
        let pArjun = TripParticipant(id: "p-arjun", kind: .friend, profileID: arjun.id, friendID: friendArjun.id, displayName: "Arjun")
        let pNikhil = TripParticipant(id: "p-nikhil", kind: .invited, friendID: pendingNikhil.id, displayName: "Nikhil", membership: .pending)
        let pGuest = TripParticipant(id: "p-guest", kind: .guest, displayName: "Tempo Driver Anna")

        let goa = Trip(
            id: "trip-goa",
            name: "Goa, Again",
            destination: "Anjuna, Goa",
            startDate: daysAgo(6),
            endDate: daysAgo(2),
            currency: .inr,
            participants: [me, pPriya, pArjun, pNikhil, pGuest],
            status: .active,
            ownerProfileID: currentUser.id,
            inviteCode: code(.tripInvite, seed: 10)
        )

        let goaExpenses: [Expense] = [
            Expense(
                id: "exp-villa",
                tripID: goa.id,
                title: "Beach villa, 3 nights",
                amount: Money(minorUnits: 18_600_00, currency: .inr),
                paidByParticipantID: me.id,
                date: daysAgo(6),
                category: .stay,
                notes: "Split without Nikhil's driver friend",
                includedParticipantIDs: [me.id, pPriya.id, pArjun.id, pNikhil.id],
                splitMethod: .equal,
                createdAt: daysAgo(6)
            ),
            Expense(
                id: "exp-shack",
                tripID: goa.id,
                title: "Shack lunch + fresh kingfish",
                amount: Money(minorUnits: 3_450_00, currency: .inr),
                paidByParticipantID: pPriya.id,
                date: daysAgo(5),
                category: .food,
                includedParticipantIDs: [me.id, pPriya.id, pArjun.id, pNikhil.id, pGuest.id],
                splitMethod: .equal,
                createdAt: daysAgo(5)
            ),
            Expense(
                id: "exp-scooters",
                tripID: goa.id,
                title: "Scooter rentals",
                amount: Money(minorUnits: 2_400_00, currency: .inr),
                paidByParticipantID: pArjun.id,
                date: daysAgo(5),
                category: .transport,
                notes: "Two scooters, Arjun and I rode; shares 2:1",
                includedParticipantIDs: [pArjun.id, me.id],
                splitMethod: .shares([pArjun.id: 2, me.id: 1]),
                createdAt: daysAgo(5)
            ),
            Expense(
                id: "exp-groceries",
                tripID: goa.id,
                title: "Groceries + breakfast run",
                amount: Money(minorUnits: 1_237_00, currency: .inr),
                paidByParticipantID: me.id,
                date: daysAgo(4),
                category: .food,
                includedParticipantIDs: [me.id, pPriya.id, pArjun.id],
                splitMethod: .equal,
                createdAt: daysAgo(4)
            ),
            Expense(
                id: "exp-souvenir",
                tripID: goa.id,
                title: "Cashews for mom",
                amount: Money(minorUnits: 850_00, currency: .inr),
                paidByParticipantID: me.id,
                date: daysAgo(3),
                category: .shopping,
                notes: "Personal — just tracking it",
                includedParticipantIDs: [me.id],
                splitMethod: .payerOnly,
                createdAt: daysAgo(3)
            ),
        ]

        // Trip 2: Manali — finalized, smaller.
        let mMe = TripParticipant(id: "pm-me", kind: .currentUser, profileID: currentUser.id, displayName: currentUser.displayName)
        let mSara = TripParticipant(id: "pm-sara", kind: .friend, profileID: sara.id, friendID: friendSara.id, displayName: "Sara")

        let manali = Trip(
            id: "trip-manali",
            name: "Manali Reset",
            destination: "Old Manali",
            startDate: daysAgo(40),
            endDate: daysAgo(35),
            currency: .inr,
            participants: [mMe, mSara],
            status: .finalized,
            ownerProfileID: currentUser.id,
            inviteCode: code(.tripInvite, seed: 11)
        )

        let manaliExpenses: [Expense] = [
            Expense(
                id: "exp-hostel",
                tripID: manali.id,
                title: "Hostel dorm beds",
                amount: Money(minorUnits: 3_200_00, currency: .inr),
                paidByParticipantID: mSara.id,
                date: daysAgo(40),
                category: .stay,
                includedParticipantIDs: [mMe.id, mSara.id],
                splitMethod: .equal,
                createdAt: daysAgo(40)
            ),
            Expense(
                id: "exp-cafe",
                tripID: manali.id,
                title: "Cafe crawl day",
                amount: Money(minorUnits: 1_875_00, currency: .inr),
                paidByParticipantID: mMe.id,
                date: daysAgo(38),
                category: .food,
                includedParticipantIDs: [mMe.id, mSara.id],
                splitMethod: .percentages([mMe.id: 6_000, mSara.id: 4_000]),
                createdAt: daysAgo(38)
            ),
        ]

        return Bundle(
            directory: [currentUser, priya, arjun, sara, rohit],
            friends: [friendPriya, friendArjun, friendSara, pendingNikhil],
            trips: [goa, manali],
            expenses: goaExpenses + manaliExpenses
        )
    }
}
