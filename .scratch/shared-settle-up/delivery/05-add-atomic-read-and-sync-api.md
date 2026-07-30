# Add the atomic read and synchronization API

Status: complete

## Objective

Expose authoritative snapshot, incremental, history, and explanation reads from one consistent database state.

## Scope

- Add initial snapshot and `afterVersion` reads.
- Add no-change, contiguous incremental, gap snapshot, future-version, and invalid-version responses.
- Return the complete authorized open plan after every advanced version.
- Return the latest 20 Settled items and stable 20-item history pages.
- Return full active-member or limited departed-participant projections.
- Add on-demand, versioned transfer explanations.
- Return realtime capability and current caller permissions.

## Dependencies

- [Build the obligation and allocation engine](03-build-obligation-and-allocation-engine.md)
- [Add the versioned command core](04-add-versioned-command-core.md)

## Acceptance criteria

- Version, plan, group state, setting audit, completion timestamp, history, and cursor come from one repeatable-read snapshot.
- Incremental ranges are contiguous and ordered.
- Missing or expired ranges return a compact authoritative snapshot.
- Future versions return `VERSION_AHEAD` without changing state.
- Departed participants cannot read unrelated plan or history data.
- Concurrent new history does not duplicate or skip older pages.

## Verification

- Test initial, no-change, incremental, gap, expired, future, and invalid requests.
- Test duplicate and out-of-order event reconciliation inputs.
- Test active, nonmember, departed nonzero, departed zero, and rejoined reads.
- Test keyset pagination during concurrent new settlement creation.
- Test obsolete transfer explanations in both plan modes.

## Out of scope

- Mutation routes.
- Pusher delivery.
- iPhone UI.
