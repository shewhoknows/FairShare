# Backend setup (CloudKit)

BillBandit's live backend is CloudKit — chosen because the app already uses
Sign in with Apple, it needs zero servers to run, and it's the cleanest
Apple-native path to real multi-user sync.

Until you complete the steps below, run the app in **development mode**
(Debug builds default to it): seeded in-memory data, full feature flow,
nothing leaves the device. The dev/live boundary is a single switch in
`AppEnvironment.detect()` — there is no fake "live" behavior anywhere.

## 1. Apple Developer configuration

1. In Xcode, select the **BillBandit** target → *Signing & Capabilities*.
2. Set your **Team**. Change the bundle id if you don't own
   `app.billbandit.ios`.
3. The capabilities are already declared in
   `BillBandit/BillBandit.entitlements`:
   - **Sign in with Apple**
   - **iCloud → CloudKit**, container `iCloud.app.billbandit`
     (rename to match your team, and update
     `CloudKitBackend.defaultContainerID` accordingly).

## 2. CloudKit schema

Open the [CloudKit Console](https://icloud.developer.apple.com/) → your
container → *Schema*. Create these record types (all fields `String` unless
noted, `memberIDs` is `String List`):

| Record type | Queryable fields | Payload |
|---|---|---|
| `Profile`    | `appleUserID`, `friendCode`, `email` | `payload` (String: JSON `UserProfile`) |
| `FriendEdge` | `ownerID`                            | `payload` (JSON `Friend`) |
| `Trip`       | `ownerID`, `inviteCode`, `memberIDs` | `payload` (JSON `Trip`) |
| `Expense`    | `tripID`                             | `payload` (JSON `Expense`) |
| `Invite`     | `tripID`                             | `payload` (JSON `TripInvite`) |

Mark each listed queryable field **Queryable** in the index editor, and add
a **Queryable** index on `recordName` for every type. Records live in the
**public database**. Development builds hit the *Development* environment;
deploy the schema to *Production* before shipping.

## 3. Run it live

- On a device/simulator signed into iCloud, run a Release build, or a Debug
  build with the environment variable `BB_BACKEND=cloudkit`
  (Product → Scheme → Edit Scheme → Run → Arguments).
- Sign in with Apple on first launch; a `Profile` record with a fresh
  friend code is created automatically.

## 4. What each repository does on CloudKit

- Every record's `recordName` == the domain model's `id`; the full model is
  JSON in `payload`, duplicated queryable fields exist only for queries.
  Mapping is deliberately trivial so it's hard to get wrong.
- `trips()` = "Trip where memberIDs CONTAINS myProfileID".
- `joinTrip(code)` = query Trip by `inviteCode`, append/restore me as a
  joined participant, save.
- Deleting a trip cascades over its Expense records.
- CKError codes are mapped to human-readable `BackendError` messages.

## 5. Honest limitations (MVP scope)

- **Public database + app-level ownership fields.** Fine for a beta among
  friends; not real access control — any authenticated user of *your app*
  could technically query records. The planned follow-up is moving trips to
  the **private database + CKShare** per trip, which slots in behind
  `TripRepository`/`InviteRepository` without touching the UI.
- **Last-writer-wins** on concurrent edits (conflicts surface as a
  "changed at the same time" error and a reload). No offline queue yet —
  local caching is a documented next step.
- **People lookup** supports exact email only (a queryable field lookup);
  phone lookup intentionally throws `notSupported` with a clear message
  rather than pretending to search.
- **Universal links** (`https://billbandit.app/join/…`) additionally need
  the `applinks:billbandit.app` associated domain + an AASA file on that
  domain. Until then the `billbandit://` scheme and paste-a-link flow work.

## 6. Mock backend (dev/previews/tests)

`MockBackend` (actor) implements the same five protocols with seeded data
(`SeedData.swift`), simulated latency, and one-shot failure injection
(`setFailNextSave`) used by tests to verify failed-save handling. The
welcome screen's *"Continue in development mode"* button only exists when
the mock is active.
