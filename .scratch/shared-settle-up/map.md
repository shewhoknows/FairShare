# Shared Settle Up Wayfinder

## Destination

Define an implementation-ready settlement contract for the shared API and the active iPhone app.

The destination covers domain calculations, exact money, persistence, permissions, immutable history, synchronization, realtime delivery, degradation, and active iPhone behavior. This map does not claim implementation completion.

## Notes

- Repository: `/Users/prateekranka/Cowork/FairShare`.
- Branch: `codex/racoondesign`.
- Preserve all unrelated user changes and untracked files.
- The active iPhone root is `BillBanditInkPrototypeView`.
- Inactive legacy iPhone screens are not feature targets.
- The REST API remains authoritative.
- Delivery tickets are separate from the Wayfinder frontier.
- The Goa simulator-only PLAN v8 remains separate and unchanged.

### Delivery prerequisites

Delivery must select and record:

- Pusher credentials and cluster.
- A compatible pinned Pusher iOS package version.
- Live test accounts, groups, devices, and simulators.
- Exact source-file ownership after checking the dirty worktree.

These are delivery inputs. They are not unresolved Wayfinder decisions.

## Decisions so far

- [Lock the shared settlement contract](issues/01-lock-shared-settlement-contract.md) — The shared API and active iPhone workflow use a versioned, immutable, participant-authorized settlement contract.

## Not yet specified

No unresolved Wayfinder decisions.

## Out of scope

- Web interface parity.
- Push notifications.
- Money movement or payment processing.
- Partial settlement or Settle All.
- Counterparty approval.
- Administrator settlement overrides or promotion controls.
- Global activity reconstruction.
- Broad release, App Store, or TestFlight work.
- Inactive iPhone navigation refactoring.
- Goa PLAN v8 changes.
