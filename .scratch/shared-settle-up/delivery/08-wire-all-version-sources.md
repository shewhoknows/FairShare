# Wire every version source

Status: complete

## Objective

Recalculate and version settlement state exactly once after every plan-affecting mutation.

## Scope

- Wire expense creation, update, and deletion.
- Wire settlement and reversal.
- Wire membership join, departure, and rejoin while preserving participant identity.
- Wire actual simplification changes.
- Wire archive, restore, and finalize when write availability changes.
- Update the prior open state and completion timestamp.
- Append one journal and outbox row through the command core.

## Dependencies

- [Add the versioned command core](04-add-versioned-command-core.md)

## Acceptance criteria

- Each listed mutation advances exactly one version.
- A no-op setting request and idempotent replay advance zero versions.
- Expense edits preserve settlement and reversal history.
- A membership change cannot silently remove a participant with an unsettled position.
- Lifecycle-only changes never invent a completion timestamp.

## Verification

- Add one focused integration scenario for every mutation source.
- Assert exact version, journal, and outbox deltas.
- Assert the resulting direct and simplified plan after each change.
- Assert null, set, preserved, and cleared completion timestamps.
- Search every expense, membership, group-lifecycle, and transaction mutation before closure.

## Out of scope

- Global activity reconstruction.
- Membership-management UI.
- Administrator promotion controls.
