# Lock down legacy transaction writes

Status: complete

## Objective

Prevent every group-scoped legacy transaction route from bypassing the canonical settlement contract.

## Scope

- Inventory all callers of `/api/transactions` and `/api/mobile/transactions`.
- Move the active iPhone flow and OpenAPI contract to the canonical endpoint.
- Keep non-group transactions in an explicit separate branch.
- Convert group-scoped legacy routes into strict current-plan adapters.
- Exact-convert the legacy amount to canonical minor units.
- Match one exact complete current transfer inside the shared transaction.
- Derive a deterministic adapter operation identity.
- Preserve compile compatibility for inactive iPhone files without adding navigation work.

## Dependencies

- [Add canonical mutation APIs](06-add-canonical-mutation-api.md)

## Acceptance criteria

- A group-scoped legacy request can create only one exact current full settlement.
- Arbitrary parties, partial amounts, changed amounts, and stale transfers fail.
- Concurrent identical legacy requests commit once.
- Non-group transaction behavior remains explicit and unchanged.
- No known group settlement caller bypasses shared authorization, version, allocation, or uniqueness rules.

## Verification

- Test both legacy routes and every known caller contract.
- Test arbitrary pair, partial amount, changed amount, duplicate concurrency, and departed access.
- Test active iPhone and OpenAPI migration.
- Run focused non-group transaction regression checks.
- Search again for all transaction creation calls before closing the ticket.

## Out of scope

- New web interface behavior.
- Legacy iPhone navigation refactoring.
- Removing non-group transactions.
