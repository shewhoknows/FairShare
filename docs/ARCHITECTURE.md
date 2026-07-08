# Architecture

BillBandit is a small, strictly layered SwiftUI app. The rule that shapes
everything: **views render state and forward intents; every calculation and
policy lives in a tested, platform-independent service.**

```
┌────────────────────────────────────────────────────────┐
│ Features/  (SwiftUI screens + @Observable view models) │
│ DesignSystem/  (tokens + reusable receipt components)  │
├────────────────────────────────────────────────────────┤
│ Data/  repository PROTOCOLS                            │
│   ├── CloudKitBackend   (live, multi-user)             │
│   └── MockBackend       (seeded, dev/previews/tests)   │
├────────────────────────────────────────────────────────┤
│ Domain/  models + engines — pure Swift, zero UI,       │
│          zero networking, fully unit-tested            │
└────────────────────────────────────────────────────────┘
```

## Domain (`BillBandit/Domain`)

- **Models** — `Money` (integer minor units + `Currency`), `UserProfile`,
  `Friend`, `TripParticipant` (kind: currentUser/friend/invited/guest;
  membership: joined/pending/removed), `Trip` (status active/finalized),
  `Expense`, `SplitMethod` (equal / exact / percentages-in-basis-points /
  shares / payerOnly), invite models, `LoadState`/`SaveState`/`BackendError`.
- **SplitEngine** — expense → per-person owed minor units. Largest-remainder
  rounding, deterministic tie-breaking; the shares always sum *exactly* to
  the expense amount.
- **SettlementEngine** — trip + expenses → paid/owes/net per person (nets
  provably sum to zero) + greedy simplified settlement instructions in pure
  integer arithmetic (no epsilons).
- **ExpenseValidator / TripValidator** — human-readable problems keyed to
  form fields.
- **FriendCodeService** — `BB-`/`TR-` codes: unambiguous 31-symbol alphabet,
  checksum symbol, forgiving parser.
- **InviteLinkService** — builds/resolves `https://billbandit.app/join/…`
  and `billbandit://join/…`, including pasted-text resolution.
- **TripSummaryComposer** — shareable plain-text bill/invite/code messages.

Key invariants the tests pin down:

1. Any valid split sums exactly to the expense amount.
2. All nets in a trip sum to exactly zero.
3. Applying the settlement instructions zeroes every balance.
4. Same input → same output (deterministic rounding and ordering).
5. Editing/removing participants never orphans an expense: participants
   referenced by expenses are only ever *marked* removed, and the engines
   still count them.

## Data (`BillBandit/Data`)

`RepositoryProtocols.swift` defines the five seams (`AuthRepository`,
`FriendsRepository`, `TripRepository`, `ExpenseRepository`,
`InviteRepository`) bundled as `BackendServices`.

- **CloudKitBackend** implements all five against CloudKit
  (see BACKEND_SETUP.md for schema + honest limitations).
- **MockBackend** is an actor holding seeded in-memory state with simulated
  latency and injectable failures. It exists for previews, tests, and the
  explicit development mode — it is never silently used in a release build.

Backend selection happens once, in `AppEnvironment.detect()`:
Debug → mock (override with env var `BB_BACKEND=cloudkit`);
Release → CloudKit (override with `BB_BACKEND=mock` for TestFlight sanity runs).

## App (`BillBandit/App`)

- `BillBanditApp` builds the `AppEnvironment` (DI container) and
  `SessionStore` once and injects them via `.environment`.
- `SessionStore` owns auth phase (`restoring` / `signedOut` / `signedIn`)
  and the Sign in with Apple ceremony.
- `DeepLinkRouter` parses incoming URLs into `DeepLink` values; `RootView`
  presents the join-trip sheet once the user is signed in.

## Features (`BillBandit/Features`)

One folder per area — Auth, Trips, Friends, Participants, Invites,
Expenses, Ledger, Balances, FinalBill, Settings. Screens with nontrivial
state have an `@Observable @MainActor` view model that talks only to the
repository protocols. `TripDashboardViewModel` is shared by the dashboard,
ledger, balances and final-bill screens so they always agree on state.

## Testing strategy

Everything below the view layer is platform-independent and compiled a
second time as the SwiftPM target `BillBanditCore` (see `Package.swift`),
so the whole test suite runs with `swift test` on macOS or Linux — no
simulator required. The same test files also run in Xcode (`⌘U`) against
the app target via a conditional `@testable import`.
