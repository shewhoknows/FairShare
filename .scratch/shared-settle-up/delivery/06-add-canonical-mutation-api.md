# Add canonical mutation APIs

Status: complete

## Objective

Expose safe full-transfer settlement, append-only reversal, and administrator simplification commands.

## Scope

- Add canonical settlement, reversal, and setting routes.
- Require expected versions and idempotency keys.
- Validate the exact current full transfer and canonical money.
- Persist immutable server timestamps, notes, and allocation snapshots.
- Enforce participant-only settlement and reversal.
- Enforce administrator-only setting changes.
- Return refreshed authoritative state after a successful command.
- Keep Settled limited to settlement and reversal records.

## Dependencies

- [Add the versioned command core](04-add-versioned-command-core.md)
- [Add the atomic read and synchronization API](05-add-atomic-read-and-sync-api.md)

## Acceptance criteria

- Either transfer participant can settle or reverse.
- An unrelated member or administrator cannot do so.
- Partial, changed, arbitrary, and stale transfers are rejected.
- One settlement has at most one reversal.
- Setting no-ops create no audit or version.
- Archived groups reject writes and finalized groups permit settlement.

## Verification

- Test payer, recipient, unrelated administrator, member, nonmember, and departed access.
- Test full amount, partial amount, changed amount, stale version, duplicate request, and key reuse.
- Test immutable note and server timestamp behavior.
- Test second reversal, archived, finalized, and setting no-op behavior.
- Confirm that no update or delete settlement route exists.

## Out of scope

- Web interface changes.
- Partial settlement.
- Counterparty approval.
- Settle All.
