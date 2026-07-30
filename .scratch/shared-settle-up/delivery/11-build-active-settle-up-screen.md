# Build the active Settle Up screen

Status: complete

## Objective

Build and connect the shared Settle Up interface through `BillBanditInkPrototypeView`.

## Scope

- Add Settle Up navigation to the active group flow.
- Build `Your transfers`, `Everyone`, and collapsed `Settled` sections without duplicate rows.
- Show current simplification state and latest setting audit.
- Enable the toggle only for active administrators.
- Add participant-only settlement and reversal actions.
- Add exact confirmation, immutable timestamp explanation, and optional group-visible note.
- Add direct and simplified transfer details on demand.
- Add 20-item Settled pagination.
- Render departed participants and limited-access projections safely.
- Implement all loading, updating, degraded, offline, archived, finalized, empty, conflict, and focused error states.

## Dependencies

- [Add the iPhone settlement client](10-add-ios-settlement-client.md)

## Acceptance criteria

- Every active member can see the complete group plan and history.
- Only a payer or recipient sees an enabled settlement or reversal action.
- An unrelated administrator remains read-only for that transfer.
- No partial amount, counterparty approval, or Settle All action appears.
- A stale confirmation cannot submit a refreshed amount automatically.
- Empty state shows `Everyone is settled` and an optional server completion timestamp.
- Inactive legacy navigation remains unchanged.

## Verification

- Run focused view-model or UI checks for payer, recipient, unrelated administrator, member, departed nonzero, and departed zero states.
- Run focused simulator flows for archive, finalize, empty, conflict, pagination, explanation failure, realtime degradation, and offline state.
- Before Xcode work, run `/Users/prateekranka/.codex/bin/disk-preflight.sh`.
- If focused XCTest evidence is needed, use `/Users/prateekranka/.codex/bin/xctest-focused.sh` with an exact already-booted simulator UDID.
- Store result bundles in a durable FairShare project path.

## Out of scope

- Web interface parity.
- Inactive iPhone screens.
- Broad visual redesign.
- App Store screenshots.
