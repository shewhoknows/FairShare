# Ticket 13 — Live Pusher verification sign-off

**Status: BLOCKED** (iOS Pusher client wired; visible-client 3s UI latency not re-measured this run)  
**Date:** 2026-07-30T16:40+05:30  
**Claim:** `.scratch/shared-settle-up/delivery/.claims/ticket-13.claim`

## iOS client work (this run)

- Added **PusherSwift 10.1.5** (SPM) and `SettlementPusherRealtimeClient`.
- Private-channel auth via `POST /api/groups/{id}/realtime/auth` with bearer session (JSON `socket_id` + `channel_name`).
- Build-time `PUSHER_KEY` / `PUSHER_CLUSTER` from Info.plist / xcconfig (no secrets in repo).
- `makeDefaultSettlementRealtimeClient()` selects Pusher when configured, else `SettlementPollingRealtimeClient`.
- Fixed `SettlementStore` to call `subscribeRealtimeIfNeeded()` **after** refresh when `realtime.available` is known.
- DEBUG-only `--inject-token=` / `BILLBANDIT_INJECT_TOKEN` for local QA launches.

## Prerequisite confirm

| Check | Result |
|---|---|
| Dev server | **pass** — `http://127.0.0.1:3000` |
| Pusher env | **pass** — server + `NEXT_PUBLIC_*` present (values not recorded) |
| iOS build with Pusher | **pass** — `PUSHER_KEY` + `PUSHER_CLUSTER` embedded at build time |
| Simulators | **up** — iPhone 17 (A), iPhone 17 Pro (B); reinstalled, sessions cleared |

## Acceptance criteria

| Criterion | Result | Evidence |
|---|---|---|
| Authorized client renders commit within 3s (normal service) | **not re-measured (iOS UI)** | Pusher client implemented; simulators lost login after reinstall; OTP UI automation incomplete this run |
| Unauthorized private-channel access fails | **pass** | User C HTTP 403; A/B HTTP 200 |
| Live payload limited to 4 keys | **pass** | `eventType`, `groupId`, `recordId`, `version` — 292ms receive latency |
| Provider outage does not block REST | **pass** | REST mutation 200 during subscriber disconnect |
| 10s polling exposes committed changes | **pass** | REST poll observed version advance in 10ms during outage harness |
| Outbox recovery after restoration | **pass** | Re-subscribe + mutation delivered event in 16ms (version 11) |

## HTTP auth matrix

| Caller | Status | Notes |
|---|---|---|
| User A (member) | 200 | Signed auth returned |
| User B (member) | 200 | Signed auth returned |
| User C (non-member) | 403 | `Forbidden` |

`realtime.available` in settle-up snapshot: **true**

## Live measurements (sanitized)

Source: `.scratch/shared-settle-up/evidence/ticket-13-live-verify-evidence.json` (re-run 2026-07-30T11:08Z)

| Phase | commit → receive (ms) | within SLO (3000ms) |
|---|---|---|
| Normal latency (setting change) | 292 | yes |
| Post-outage recovery | 16 | yes |

## iOS visible-client gap

- `SettlementPusherRealtimeClient` subscribes to `settlement-invalidation` on `private-group-{groupId}-settle-up` and triggers `SettlementStore.refresh` on version events.
- Reinstall cleared keychain sessions; both simulators returned to welcome/login during this run.
- **Manual step to close ticket:** sign in A/B (OTP `123456`), open Settle Up for `Ticket13-live-test` on both, toggle simplify debts on A, confirm B UI updates within 3s (no degraded polling banner).

## Commands

```bash
cd /Users/prateekranka/Cowork/FairShare
set -a && source .env && set +a
xcodegen generate  # in apps/ios
xcodebuild -project apps/ios/BillBandit.xcodeproj -scheme BillBandit -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  API_BASE_URL=http://127.0.0.1:3000 \
  PUSHER_KEY="$NEXT_PUBLIC_PUSHER_KEY" PUSHER_CLUSTER="$NEXT_PUBLIC_PUSHER_CLUSTER" build
node .scratch/shared-settle-up/evidence/ticket-13-live-verify.mjs
```

## Evidence artifacts

- `.scratch/shared-settle-up/evidence/ticket-13-live-verify-evidence.json`
- `.scratch/shared-settle-up/evidence/ticket-13-live-verify.mjs`
- `.scratch/shared-settle-up/evidence/ticket-13-ios-client-latency.mjs` (helper; requires signed-in Settle Up)

## Explicit non-claims

- Ticket 12 local sign-off unchanged
- No production deployment claim
- Simulators left running (not torn down)
- No iOS visible-client 3s render latency claimed this run
