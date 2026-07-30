# Build the obligation and allocation engine

Status: complete

## Objective

Implement one mode-independent ledger and deterministic direct and simplified projections.

## Scope

- Build exact obligation components from expenses and splits.
- Reconcile reciprocal pair obligations per currency.
- Replay effective settlements and immutable allocation snapshots.
- Create residual credits when edited obligations cannot absorb a prior payment.
- Implement deterministic path allocation and stable transfer identifiers.
- Implement direct and Splitwise-style simplified projections.
- Produce direct expense explanations and simplified balance explanations.
- Calculate open-to-empty transitions.

## Dependencies

- [Migrate exact money](01-migrate-exact-money.md)
- [Add participant and settlement state](02-add-participant-and-settlement-state.md)

## Acceptance criteria

- Direct and simplified projections have identical participant net balances per currency.
- Simplified output is deterministic and reduced without a global-minimum claim.
- A simplified settlement never reappears as unpaid direct debt after a mode change.
- Every allocation snapshot totals the immutable settlement amount.
- Reversal neutralizes exactly one settlement without editing it.
- Stable input produces stable ordered output and transfer IDs.

## Verification

- Prove the A-to-B, B-to-C, A-to-C chained-settlement vector.
- Prove reciprocal, expense increase, expense decrease, deletion, reversal, and toggle vectors.
- Prove residual-credit rendering and same-currency enforcement.
- Prove deterministic ties and stable identifiers.
- Compare direct and simplified net balances for every fixture.
- Measure the largest observed group fixture without changing the contract.

## Out of scope

- HTTP routes.
- Authorization.
- iPhone rendering.
