# Migrate exact money

Status: complete

## Objective

Add canonical currency minor-unit money without changing existing financial meaning.

## Scope

- Inventory every supported currency and every `Float` amount used by expenses, splits, and transactions.
- Add an explicit versioned currency-exponent registry.
- Add nullable minor-unit and exponent columns through an expand-only migration.
- Backfill through exact decimal parsing and exact round-trip validation.
- Record unsupported or nonrepresentable rows without rounding them.
- Block Settle Up writes only for affected groups.
- Dual-write legacy compatibility and canonical columns.

## Dependencies

None.

## Acceptance criteria

- Settlement calculations and equality checks use canonical minor units only.
- Existing financial columns and values remain unchanged.
- Existing and new groups retain their current ledger totals after conversion.
- Unsupported currencies and nonrepresentable values produce explicit migration issues.
- No conversion silently rounds or repairs money.

## Verification

- Compare pre-migration and post-migration group, expense, split, and transaction counts.
- Compare representative balances before and after canonical conversion.
- Prove zero-, two-, and three-exponent currency vectors.
- Prove unsupported currency and nonrepresentable value behavior.
- Prove new writes dual-write equivalent values.

## Out of scope

- Dropping legacy `Float` columns.
- Audited correction of a discovered production data issue.
- Settlement plan calculations.
