# Verify live Pusher latency

Status: blocked (iOS Pusher client wired; visible-client 3s UI latency not re-measured after reinstall)

## Blocker notes (2026-07-30, post-iOS-client)

- iOS: `SettlementPusherRealtimeClient` + PusherSwift 10.1.5 added; subscribe-after-refresh fix applied.
- Server re-verify: **pass** — auth A/B 200, C 403; live delivery 292ms; 4-key payload; outage + recovery pass.
- iOS visible-client 3s render: **not re-measured** — simulator reinstall cleared sessions; manual OTP login + Settle Up navigation required.
- Evidence: `.scratch/shared-settle-up/evidence/ticket-13-live-signoff.md`, `ticket-13-live-verify-evidence.json`.

## Objective

Prove the live three-second update target and live Pusher authorization, privacy, and recovery behavior.

## Scope

- Use two authorized active clients in one isolated test group.
- Use one unauthorized identity for private-channel rejection.
- Record settlement, reversal, and simplification-setting updates.
- Inspect the live event shape without recording financial data.
- Interrupt provider delivery while keeping REST settlement available.
- Verify visible-client polling and outbox recovery after restoration.

## Dependencies

- [Verify the local shared settlement contract](12-verify-local-shared-settlement-contract.md)
- Pusher credentials and cluster.
- Two authorized active clients.
- One unauthorized identity.
- One isolated test group.

## Acceptance criteria

- Another visible authorized client renders a committed version within three seconds under normal service.
- Unauthorized private-channel access fails.
- The live payload contains exactly event type, group ID, record ID, and version.
- Provider outage does not block REST settlement.
- Ten-second polling exposes committed changes during outage.
- Pending outbox delivery recovers after provider restoration.

## Verification

- Record sanitized commit, version, receive, and render timestamps.
- Record authorization results and payload keys only.
- Record the outage interval, polling recovery, and resumed delivery.
- Do not record names, notes, amounts, balances, or other financial data in realtime evidence.

## Out of scope

- Local implementation sign-off.
- Pusher account creation.
- Production rollout.
- Push notifications.
- Broad performance testing.

Remaining step: sign in both iOS simulators, open Settle Up on `Ticket13-live-test`, mutate on A, confirm B renders within 3s via Pusher (not polling banner).
