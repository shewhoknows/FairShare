# Add the versioned command core

Status: complete

## Objective

Provide one atomic command boundary for authorization, idempotency, versioning, and durable invalidation.

## Scope

- Implement active-member, participant, departed-participant, administrator, archived, and finalized guards.
- Implement the complete access matrix from the specification.
- Add canonical request hashing and idempotent replay.
- Add expected-version validation and compare-and-swap or serializable writes.
- Recompute the exact selected transfer before commit.
- Advance one group version and append one journal and outbox row.
- Recalculate open state and completion timestamp.
- Define typed command errors and conflict snapshots.

## Dependencies

- [Add participant and settlement state](02-add-participant-and-settlement-state.md)
- [Build the obligation and allocation engine](03-build-obligation-and-allocation-engine.md)

## Acceptance criteria

- One successful command creates one business result, version, journal row, and outbox row.
- An identical replay creates no new rows or version.
- Key reuse with another payload fails explicitly.
- Two commands cannot commit against the same expected version.
- Every open transfer has an authorized payer or recipient path.
- An unrelated administrator cannot settle or reverse.

## Verification

- Test every access-matrix row at the service boundary.
- Test duplicate replay, changed-key reuse, stale version, and concurrent writers.
- Test archived, finalized, departed-nonzero, departed-zero, and rejoined states.
- Assert exact version, journal, operation, and outbox counts.

## Out of scope

- Public HTTP routes.
- Pusher publication.
- Screen behavior.
