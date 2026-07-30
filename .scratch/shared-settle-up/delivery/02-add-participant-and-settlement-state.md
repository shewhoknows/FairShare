# Add participant and settlement state

Status: complete

## Objective

Add stable participant identity and the append-only persistence needed by Settle Up.

## Scope

- Preserve one group participant identity across leave and rejoin.
- Add historical display snapshots and active or departed state.
- Add group simplification, settlement-version, prior-open-state, and completion fields.
- Backfill simplification to enabled for every existing group.
- Add settlement allocation, reversal, setting-audit, idempotent-operation, version-journal, and outbox records.
- Link existing transactions to stable payer and recipient participants without inventing an initiating actor.
- Prevent financial history from disappearing through membership or group cascades.

## Dependencies

- [Migrate exact money](01-migrate-exact-money.md)

## Acceptance criteria

- Existing groups and transactions retain their financial meaning.
- Existing and new groups have simplification enabled.
- A departed participant remains identifiable and can rejoin with the same participant ID.
- New and migrated always-balanced groups have a null completion timestamp.
- Settlement and reversal storage is append-only.

## Verification

- Run the expand migration against representative fixtures.
- Compare all pre-migration and post-migration record counts and references.
- Verify leave, departed identity, rejoin, and historical-name behavior.
- Verify that a missing legacy actor renders as unknown.
- Verify uniqueness for reversal, operation, journal-version, and outbox identities.

## Out of scope

- Destructive cleanup migrations.
- User-interface changes.
- Reconstructing a full global activity feed.
