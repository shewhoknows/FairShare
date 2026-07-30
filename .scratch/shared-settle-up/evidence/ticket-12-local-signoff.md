# Ticket 12 — Local shared settlement contract sign-off

**Status: PASS**  
**Date:** 2026-07-30T15:40+05:30  
**Branch:** `codex/racoondesign`  
**Remote:** origin (GitHub)  
**Agent:** `lane-D-tests-contract`  
**Claim:** `.scratch/shared-settle-up/delivery/.claims/ticket-12.claim`  
**Scope:** Tickets 01–12 local verification. Ticket 13 not claimed or run.

## Prerequisite sync

| Ticket | Delivery status | Claim status |
|---|---|---|
| 09 Pusher dispatcher | complete | complete (Lane B) |
| 10 iPhone client | complete (synced by Lane D) | complete (Lane C) |
| 11 Active Settle Up screen | complete (synced by Lane D) | complete (Lane C) |

## Commands run

```bash
# Web contract harness
cd apps/web && bash tests/settlement/run-local-signoff.sh

# iOS focused client tests (booted iPhone 17 simulator)
/Users/prateekranka/.codex/bin/disk-preflight.sh
xcrun simctl boot 3D6F65CE-C50F-4CE5-BDA3-5B314314FB34
/Users/prateekranka/.codex/bin/xctest-focused.sh \
  --udid 3D6F65CE-C50F-4CE5-BDA3-5B314314FB34 \
  --project apps/ios/BillBandit.xcodeproj \
  --scheme BillBandit \
  --only-testing BillBanditTests/SettlementStoreTests \
  --result-bundle .scratch/shared-settle-up/evidence/xcresults/ticket-12-settlement-store-20260730T1545Z.xcresult
```

## Results

| Check | Result | Notes |
|---|---|---|
| Prisma generate | **pass** | |
| TypeScript typecheck | **pass** | |
| Settlement contract unit tests | **pass** | money, ledger, transfer IDs |
| Outbox unit tests | **pass** | payload, backoff, auth matrix, bootstrap idle |
| Outbox DB integration (lease/retry) | **skipped** | `DATABASE_URL` not set — not required for local sign-off |
| iOS SettlementStoreTests (7 tests) | **pass** | 0 failures |
| Live Pusher latency (Ticket 13) | **not run** | out of scope |

## Contract vectors verified locally

**Domain / money (web)**
- Currency registry: 0/2/3 exponent currencies; unsupported rejection
- Canonical decimal parsing without silent rounding
- Stable SHA-256 transfer identifiers
- Chained debt simplified projection (A→B, B→C ⇒ A→C)
- Reciprocal netting (10 vs 4 ⇒ 6)
- Simplified settlement does not reappear as direct debt after mode change
- Direct and simplified net-balance parity on fixtures

**Outbox / realtime (web, no live Pusher)**
- Payload limited to `eventType`, `groupId`, `recordId`, `version`
- Exponential backoff bounded at 60s with jitter
- Channel auth: active member ✓, departed nonzero ✓, departed zero ✗, nonmember ✗
- Dispatcher idle when Pusher credentials absent
- Bootstrap starts dispatcher only when configured

**iPhone client (SettlementStoreTests)**
- Stale REST response cannot regress applied version
- Duplicate/out-of-order realtime events coalesce
- `no_change` sync preserves cached plan
- Limited read scope isolates caller transfers
- Unrelated administrator cannot settle
- Minor-unit formatting (USD 2-exp, JPY 0-exp)
- Mock snapshot refresh succeeds with `realtime.available: false`

**Degraded operation**
- Server reports `realtime.available: false` when Pusher unconfigured (`isRealtimeConfigured()`)
- `SettlementStore` polls every 10 seconds while visible when realtime unavailable (code inspection + Lane C tests)

## Evidence artifacts

- `.scratch/shared-settle-up/evidence/xcresults/ticket-12-settlement-store-20260730T1545Z.xcresult`
- `apps/web/tests/settlement/run-local-signoff.sh`

## Explicit non-claims

- No live Pusher credentials used
- No Ticket 13 latency verification
- No web parity, deployment, App Store, or Goa PLAN v8 claims

## Sign-off

**Ticket 12 local sign-off: PASS** (independent of Ticket 13)
