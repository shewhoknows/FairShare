# Shared Settle Up Specification

Status: approved planning contract

## 1. Scope and authority

- Ship the shared API and active iPhone Settle Up workflow.
- Do not add web interface parity.
- The server owns money, ledger state, plans, versions, permissions, timestamps, and history.
- The client renders authoritative projections and submits commands.
- Open transfers are derived projections, not checked database rows.
- Settlement is bookkeeping. It does not move money.

## 2. Delivery prerequisites

Local implementation and sign-off require:

- A compatible pinned Pusher iOS package version.
- Confirmed file ownership after checking the dirty worktree.

Live Pusher verification additionally requires:

- Pusher credentials and cluster.
- Two authorized active clients.
- One unauthorized identity.
- One isolated test group.

Missing live prerequisites do not block local implementation, degraded-mode verification, or local sign-off.

## 3. Canonical money representation

Use `(currencyCode, currencyExponent, minorUnits)` as the canonical amount.

- `minorUnits` is a signed 64-bit database integer.
- API amounts are formatted from minor units as decimal strings.
- Normalize currency codes to uppercase.
- Maintain an explicit, versioned currency-exponent registry.
- Include every currency accepted by the product.
- Do not use a default exponent.
- Reject unsupported currencies.
- Do not use `Float` equality for plan or mutation validation.
- Hash and compare currency, exponent, and minor units.

Build an opaque transfer identifier by SHA-256 hashing this canonical sequence and encoding it as base64url:

```text
settle-up:v2
groupId
settlementVersion
mode
currencyCode
currencyExponent
minorUnits
payerParticipantId
recipientParticipantId
```

### Float migration

Use an expand-first dual-column migration for every ledger amount used by settlement calculations.

1. Add nullable minor-unit and exponent columns.
2. Read each existing `Float` through its database text representation.
3. Parse that text with exact decimal arithmetic.
4. Multiply by the registered currency exponent.
5. Accept the value only when the result is an integer.
6. Verify an exact formatted round trip.
7. Record unsupported or nonrepresentable rows in a migration-issue table.
8. Do not round or repair them automatically.
9. Disable Settle Up writes for affected groups with `MONEY_REPRESENTATION_UNAVAILABLE`.
10. Resolve affected rows only through an explicit audited correction.
11. Dual-write compatibility and canonical columns while legacy callers remain.
12. Switch settlement calculations to minor units only after the backfill audit passes.
13. Do not drop `Float` columns in this release.

## 4. Stable participant identity

Maintain one stable group participant identity across membership changes.

Each participant needs:

- A stable participant ID.
- The group ID and associated user ID.
- A historical display-name snapshot.
- Active or departed state.
- Join and departure timestamps.

Rules:

- Leaving does not delete historical participant identity.
- Rejoining reuses the same participant identity.
- Settlement records reference stable participant IDs.
- Existing transactions backfill payer and recipient participant references.
- Historical names remain renderable after membership changes.
- Legacy records with no known initiating actor render `Recorded by Unknown member`.
- Do not infer an initiating actor from payer or recipient.

## 5. Mode-independent obligation ledger

An obligation component is one exact expense-split obligation from its debtor to the expense payer. Its identity contains the expense, split, debtor participant, creditor participant, currency, and minor-unit amount.

Build one reconciled obligation graph per currency:

1. Create current obligation components from current expenses and splits.
2. Exclude self-obligations.
3. Aggregate repeated components while retaining contribution attribution.
4. Deterministically net reciprocal obligations between the same pair.
5. Replay effective settlements by server timestamp and settlement ID.
6. Use each settlement’s stored allocation snapshot first.
7. Reallocate unmatched value through deterministic current obligation paths.
8. If no path absorbs the remainder, create an explicit residual credit from recipient to payer.
9. Exclude reversed settlements from replay.
10. Preserve historical allocation snapshots unchanged.

### Settlement allocation snapshot

Store this immutable data with every settlement:

- Source settlement version.
- Mode used at settlement.
- Algorithm version.
- Currency and minor-unit amount.
- Allocation paths.
- Flow amount for each path.
- Ordered obligation-component references.

The sum of path-flow amounts must equal the settlement amount.

Path selection is deterministic:

1. Prefer stored paths during reconciliation.
2. For a new allocation, prefer the fewest hops.
3. Break equal-hop ties by stable component identifiers.
4. Allocate the path bottleneck.
5. Repeat until the amount is allocated or no path remains.

## 6. Required allocation behavior

### Chained debt

If A owes B 10, B owes C 10, and simplified mode proposes A pays C 10, store the path `A -> B -> C` with flow 10. After settlement, direct mode shows no remaining obligation. Disabling simplification does not recreate either paid debt.

### Reciprocal debt

If A owes B 10 and B owes A 4, the reconciled direct obligation is A owes B 6. Settlement consumes six. Reversal restores six.

### Expense increase

After the A-to-C settlement, increasing A-to-B from 10 to 15 leaves A owing B 5.

### Expense decrease or deletion

If a satisfied obligation shrinks or disappears, retain the payment. Reuse the valid portion of the stored path and represent unmatched value as an explicit recipient-to-payer credit. Never recreate a paid obligation.

### Participant or currency edit

Do not substitute unavailable stored components across currencies. Reconcile within the same currency or retain a residual credit.

### Reversal and mode toggle

A reversal removes the settlement from active replay but never edits its record. A mode toggle changes only the projection. It never changes allocations or history.

## 7. Reconciliation invariants

For each currency:

- Total debit equals total credit.
- Direct and simplified projections have identical participant net balances.
- No calculation crosses currency boundaries.
- No active allocation consumes more path capacity than exists.
- Stored path-flow totals equal the immutable settlement amount.
- Unallocatable value remains an explicit residual credit.
- Paid allocation does not reappear unless reversed or a later expense adds new value.
- Reversal never edits the original settlement.
- Toggling modes changes no ledger value.
- Stable input produces stable ordered output.

## 8. Plan projections

### Direct mode

- Show only remaining reconciled pairwise obligations.
- Aggregate repeated obligations between the same pair.
- Net reciprocal obligations.
- Do not reroute an open direct obligation through an unrelated participant.
- Explain contributing expenses and settlement-credit adjustments.

### Simplified mode

- Calculate participant net balances from the reconciled ledger.
- Select a debtor by descending debit, then participant ID.
- Select a creditor by descending credit, then participant ID.
- Transfer the smaller remaining amount.
- Repeat until balances reach zero.
- Aggregate repeated payer-recipient results.
- Call the output reduced or simplified.
- Never call it mathematically minimal or globally optimal.

## 9. Group setting and history projections

- Add `Group.simplifyDebts`, default `true`.
- Backfill every existing group to `true`.
- Only an active `ADMIN` can change it.
- Every permitted Settle Up reader can see it.
- A no-op creates no version or audit event.
- A real change recalculates open transfers only.

Keep two projections distinct:

1. **Settled** contains settlement and reversal records only. Return the latest 20 initially and use stable 20-item cursor pagination.
2. **Latest simplification audit** contains the latest actual setting change, actor, and server timestamp. Show it beside the toggle, never in Settled.

## 10. Access matrix

| Caller | Read plan | Read history | Settle or reverse | Change setting | Realtime channel |
|---|---|---|---|---|---|
| Active member unrelated to transfer | Complete | Complete | No | `ADMIN` only | Yes |
| Active payer or recipient | Complete | Complete | Own transfers | `ADMIN` only | Yes |
| Departed participant with unsettled position | Own transfers | Related history | Own transfers | No | Yes |
| Departed participant at zero | No | No | No | No | No |
| Rejoined participant | Active-member rules | Complete | Own transfers | `ADMIN` only | Yes |
| Two departed counterparties with an open transfer | Mutual transfer | Related history | Either participant | No | Yes |

An unsettled position means the reconciled ledger contains nonzero debit, credit, or open-transfer exposure.

Additional rules:

- Every open transfer has an authorized participant path.
- An unrelated `ADMIN` cannot settle or reverse.
- Departed access ends after the successful response that reaches zero.
- Archived groups block settlement-domain writes.
- Finalized groups allow valid settlement and reversal.
- A reversal can reopen a finalized plan.

## 11. Immutable records and persistence

The persistence model must represent:

- Group simplification state, settlement version, prior open state, and nullable completion timestamp.
- Stable group participants.
- Canonical minor-unit columns.
- Allocation snapshots and path rows.
- Settlement reversals.
- Simplification-setting audits.
- Idempotent operations.
- A contiguous version journal.
- A transactional outbox.

Rules:

- Treat existing `Transaction` rows as settlement records.
- Payer, recipient, amount, currency, note, actor, and timestamp are immutable.
- The server creates timestamps in UTC.
- Reversal appends one immutable row.
- One settlement has at most one reversal.
- No group-scoped API updates or deletes a settlement.
- Financial history must not cascade-delete silently.

## 12. Completion timestamp

`settlementCompletedAt` starts null for new and migrated groups that have always been balanced.

- Nonempty to empty after activation: set the server event time.
- Empty to empty: preserve the current value, including null.
- Empty to nonempty: clear it.
- Nonempty to nonempty: keep null.
- Lifecycle-only changes never create it.
- Setting or ledger changes create it only after a real nonempty-to-empty transition.

The iPhone always shows `Everyone is settled` for an empty plan. It shows a timestamp only when the server provides one.

## 13. Version and idempotency contract

Every plan-affecting command:

1. Authorizes the caller.
2. Finds any existing idempotent operation.
3. Validates the expected version when supplied.
4. Recalculates the exact transfer.
5. Writes financial and allocation rows.
6. Advances the group version exactly once.
7. Recalculates open or empty state.
8. Appends one contiguous journal row.
9. Appends one outbox row.
10. Commits atomically.

Use serializable isolation or compare-and-swap.

Canonical writes require `Idempotency-Key`.

- An identical replay returns the prior result without advancing the version.
- A changed payload with the same key returns `IDEMPOTENCY_KEY_REUSED`.
- A stale write returns `409 SETTLEMENT_VERSION_CONFLICT`.
- A conflict includes refreshed state and `requiresReconfirmation: true`.

## 14. Atomic read and synchronization API

`GET /api/groups/{groupId}/settle-up` accepts an optional `afterVersion` query. All response content comes from one repeatable-read database snapshot.

Common state includes current version, lifecycle, simplification state, latest setting audit, nullable completion timestamp, caller permissions, complete current authorized open plan, and realtime capability.

### Initial snapshot

Return `mode: "snapshot"`, the complete plan, latest 20 authorized Settled items, and a stable next cursor.

### No change

When the requested version equals current, return `mode: "no_change"`, current version, server time, and realtime capability. Do not resend plan or history.

### Contiguous incremental range

Return `mode: "incremental"`, `fromVersion`, `toVersion`, ordered version envelopes, the complete current plan, current lifecycle and permissions, and only authorized settlement or reversal rows created in the range.

The complete plan is required after every advanced version because any supported mutation can change it.

### Gap, expired range, future, and invalid version

- Missing or expired journal range: return snapshot mode with `reason: "VERSION_GAP"`.
- Future version: return HTTP 409 `VERSION_AHEAD` with a compact authoritative snapshot.
- Invalid version: return HTTP 400 without changing state.

Client rules:

- Ignore event versions at or below the applied version.
- Coalesce higher duplicate or out-of-order events.
- Discard REST responses older than applied state.
- Use snapshot fallback for a noncontiguous range.

Snapshot, plan, audit, lifecycle, history, and cursor must be mutually consistent. History uses stable `(createdAt, id)` keyset ordering.

## 15. Canonical endpoints

### History

`GET /api/groups/{groupId}/settle-up/history?cursor={cursor}` returns 20 authorized settlement or reversal records. Full access receives group history. Departed limited access receives related history. A null legacy actor renders as unknown.

### Explanation

`GET /api/groups/{groupId}/settle-up/transfers/{planTransferId}/explanation?version={version}` loads on demand and rejects obsolete transfers or versions. Direct responses contain expenses and adjustments. Simplified responses contain balances and allocation paths.

### Settlement

`POST /api/groups/{groupId}/settlements` requires:

- `Idempotency-Key`.
- Expected version.
- Plan transfer ID.
- Payer and recipient participant IDs.
- Currency code and exponent.
- Exact minor-unit amount.
- Optional group-visible note.

### Reversal

`POST /api/groups/{groupId}/settlements/{settlementId}/reversals` requires `Idempotency-Key` and expected version.

### Setting

`PATCH /api/groups/{groupId}/settlement-settings` requires `Idempotency-Key`, expected version, and Boolean `simplifyDebts`.

### Realtime authentication

`POST /api/groups/{groupId}/realtime/auth` authorizes active members and departed participants with an unsettled position. Validate the bearer session, group, `socket_id`, and exact private channel name.

## 16. Legacy endpoint decision

Known group-scoped legacy writes are `POST /api/transactions` and `POST /api/mobile/transactions`. Known callers include the active iPhone flow, inactive iPhone screens and mocks, web Dashboard and Group detail, tests, and OpenAPI.

- The new settlement endpoint is canonical.
- Update the active iPhone flow and OpenAPI.
- Mark group-scoped legacy behavior deprecated.
- Do not add web interface work.
- Keep non-group transaction behavior separate.

Each group-scoped legacy route becomes a strict adapter:

1. Authenticate the actor.
2. Convert the amount exactly to minor units.
3. Start the shared atomic transaction.
4. Load the current version and plan.
5. Match one exact complete current transfer.
6. Reject arbitrary, changed, partial, or noncurrent data.
7. Use the selected transfer ID and version internally.
8. Derive an operation key from route, group, actor, transfer ID, and canonical request hash.
9. Use shared uniqueness and compare-and-swap guards.
10. Return the shared result.

Concurrent identical legacy requests commit once. A request without a current exact transfer is rejected.

## 17. Plan invalidation sources

Advance one version after:

- Expense creation, update, or deletion.
- Settlement or reversal.
- Membership join, departure, or rejoin.
- Actual simplification change.
- Archive, restore, or finalize when write availability changes.

No-op setting requests and idempotent replays advance zero versions.

## 18. Durable Pusher outbox

Insert the outbox row with the business change and version journal. It contains a stable event ID, group ID, record ID, event type, version, state, attempt count, next-attempt time, lease owner and expiry, published time, and sanitized failure code.

The Pusher payload contains exactly event type, group ID, record ID, and version. It contains no names, amounts, currencies, balances, notes, or other financial data.

### Dispatcher

Run the dispatcher inside the existing Railway Next.js server process.

- Start from server-process bootstrap.
- Drain pending rows at startup.
- Wake immediately after successful commit.
- Use a short bounded periodic drain for missed wakeups.
- Lease rows through the database.
- Recover expired leases.
- Retry with exponential backoff and jitter, capped at 60 seconds.
- Mark success only after Pusher accepts publication.
- Keep provider failures pending.
- Do not require an external worker.

Publication is at least once. Use stable group-version identity and let clients ignore an already-applied version.

When Pusher is unconfigured, report realtime unavailable, keep outbox rows durable, keep the dispatcher idle, and use REST polling. Drain retained rows after configuration becomes available.

Only live verification may claim the normal target of another visible authorized client rendering a committed version within three seconds.

## 19. Active iPhone behavior

### Navigation and sections

- Add `Settle Up` under `BillBanditInkPrototypeView`.
- Do not wire inactive `MainTab` or legacy `GroupDetail`.
- `Your transfers` lists the current user’s open transfers.
- `Everyone` lists the remaining plan for full-access members.
- Departed limited users receive no unrelated rows.
- `Settled` contains collapsed settlement and reversal history only.

### Setting and confirmation

- Show the current simplification state and latest actual setting change.
- Enable the toggle only for active `ADMIN` members.
- Show payer, recipient, exact amount, and currency during confirmation.
- State that the server creates immutable date and time.
- Accept one immutable group-visible note.
- Offer no partial amount, approval, or Settle All.
- Require reconfirmation after a version conflict.

### States and synchronization

Support initial loading, current content, updating with cached content, degraded polling, offline, archived read-only, finalized with open settlement, empty with optional timestamp, history error, explanation error, and fatal initial error.

- Subscribe only while Settle Up is visible.
- Unsubscribe when inactive.
- Refetch on foreground.
- Disable writes while updating.
- Poll every ten seconds while visible when realtime is unavailable.
- Never queue a financial write for later automatic submission.

## 20. Acceptance contract

- Existing and new groups default simplification to on.
- Simplified output is deterministic and reduced, not globally minimal.
- Prior simplified settlements never reappear as unpaid direct debt.
- Exact money uses minor-unit integers.
- Unsupported or nonrepresentable money blocks writes without rounding.
- Historical participant identity survives leave and rejoin.
- Every open transfer has an authorized participant path.
- Unrelated administrators cannot settle or reverse.
- Departed nonzero participants receive only their own projection.
- Settled contains only settlements and reversals.
- Latest simplification audit appears beside the toggle.
- Always-balanced groups have no invented completion timestamp.
- Settlement and reversal records remain immutable.
- Stale canonical writes require reconfirmation.
- Canonical and legacy group writes share one command guard.
- Every synchronization response is atomically consistent.
- Every advanced response includes the complete current authorized plan.
- The outbox survives commit crashes, provider outages, and restarts.
- Pusher payload contains only the four approved fields.
- Missing realtime configuration preserves refresh and ten-second polling.
- The active iPhone route implements the specified screen.
- Local sign-off does not depend on live Pusher prerequisites.
- Web parity, push, broad release, and Goa PLAN v8 remain outside scope.

## Delivery plan

- [Migrate exact money](delivery/01-migrate-exact-money.md)
- [Add participant and settlement state](delivery/02-add-participant-and-settlement-state.md)
- [Build the obligation and allocation engine](delivery/03-build-obligation-and-allocation-engine.md)
- [Add the versioned command core](delivery/04-add-versioned-command-core.md)
- [Add the atomic read and synchronization API](delivery/05-add-atomic-read-and-sync-api.md)
- [Add canonical mutation APIs](delivery/06-add-canonical-mutation-api.md)
- [Lock down legacy transaction writes](delivery/07-lock-down-legacy-transaction-writes.md)
- [Wire every version source](delivery/08-wire-all-version-sources.md)
- [Run the durable Pusher dispatcher](delivery/09-run-durable-pusher-dispatcher.md)
- [Add the iPhone settlement client](delivery/10-add-ios-settlement-client.md)
- [Build the active Settle Up screen](delivery/11-build-active-settle-up-screen.md)
- [Verify the local shared settlement contract](delivery/12-verify-local-shared-settlement-contract.md)
- [Verify live Pusher latency](delivery/13-verify-live-pusher-latency.md)

```text
01 -> 02
01 + 02 -> 03
02 + 03 -> 04
03 + 04 -> 05
04 + 05 -> 06 -> 07
04 -> 08
04 + 05 + 06 + 08 -> 09
05 + 06 + 09 -> 10 -> 11
01 through 11 -> 12
12 + live prerequisites -> 13
```

This delivery graph is not the Wayfinder frontier.
