# Verify the local shared settlement contract

Status: complete

## Objective

Close local implementation sign-off without Pusher credentials.

## Scope

- Run focused migration, domain, API, iPhone, outbox-adapter, and degraded-polling checks.
- Verify every local acceptance criterion from the canonical specification.
- Record exact commands, fixtures, and durable result paths.
- Confirm that only intended feature files changed from the dirty baseline.
- Keep all evidence separate from Goa PLAN v8.

## Dependencies

- [Migrate exact money](01-migrate-exact-money.md)
- [Add participant and settlement state](02-add-participant-and-settlement-state.md)
- [Build the obligation and allocation engine](03-build-obligation-and-allocation-engine.md)
- [Add the versioned command core](04-add-versioned-command-core.md)
- [Add the atomic read and synchronization API](05-add-atomic-read-and-sync-api.md)
- [Add canonical mutation APIs](06-add-canonical-mutation-api.md)
- [Lock down legacy transaction writes](07-lock-down-legacy-transaction-writes.md)
- [Wire every version source](08-wire-all-version-sources.md)
- [Run the durable Pusher dispatcher](09-run-durable-pusher-dispatcher.md)
- [Add the iPhone settlement client](10-add-ios-settlement-client.md)
- [Build the active Settle Up screen](11-build-active-settle-up-screen.md)

## Acceptance criteria

- All locally provable contract requirements pass.
- Migration checks preserve existing financial rows and representative balances.
- Focused tests prove allocation, access, idempotency, concurrency, synchronization, pagination, and degraded operation.
- The active iPhone flow proves the specified screen states.
- Missing Pusher credentials do not block closure.
- No web parity, deployment, release, live latency, or Goa completion claim is made.

## Verification

- Record the branch, remote, dirty baseline, and target ownership before implementation checks.
- Run the narrowest domain and API checks that prove the contract.
- Run fake-adapter outbox, restart, duplicate, and outage scenarios.
- Verify ten-second visible polling without Pusher configuration.
- Run `/Users/prateekranka/.codex/bin/disk-preflight.sh` before Xcode build or test work.
- Use `/Users/prateekranka/.codex/bin/xctest-focused.sh` with an exact booted simulator UDID for focused XCTest evidence.
- Preserve result bundles and sanitized logs under a durable FairShare artifact path.

## Out of scope

- Live Pusher latency, authorization, payload inspection, or provider-outage evidence.
- Production deployment.
- App Store or TestFlight work.
- Goa PLAN v8 execution or evidence.
