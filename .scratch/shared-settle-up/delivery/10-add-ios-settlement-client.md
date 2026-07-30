# Add the iPhone settlement client

Status: complete

## Objective

Add canonical iPhone transport, cache, synchronization, and mutation state for Settle Up.

## Scope

- Add exact-money and participant models.
- Add snapshot, no-change, incremental, history, explanation, settlement, reversal, setting, and error models.
- Generate idempotency keys and send expected versions.
- Add and pin a compatible Pusher Swift package.
- Authorize the private channel with the existing bearer session.
- Subscribe only while Settle Up is active.
- Add foreground refresh, version coalescing, gap recovery, and snapshot fallback.
- Add visible ten-second polling when realtime is unavailable.
- Cache current state and distinguish updating, stale, and offline states.
- Never automatically retry or queue a financial command.

## Dependencies

- [Add the atomic read and synchronization API](05-add-atomic-read-and-sync-api.md)
- [Add canonical mutation APIs](06-add-canonical-mutation-api.md)
- [Run the durable Pusher dispatcher](09-run-durable-pusher-dispatcher.md)

## Acceptance criteria

- Out-of-order and duplicate events cannot regress state.
- A version conflict invalidates confirmation and requires a fresh action.
- Reconnect and foreground disable writes until authoritative state arrives.
- Missing Pusher configuration preserves REST writes and polling.
- REST failure keeps cached content visible but disables writes.
- Departed limited access cannot expose unrelated data from cache.

## Verification

- Use URL loading and Pusher adapter fakes.
- Test initial, no-change, incremental, gap, future, duplicate, out-of-order, and old-response behavior.
- Test foreground, reconnect, offline, degraded polling, and conflict scenarios.
- Test active-member and departed-limited cache isolation.
- Test that a financial command is never auto-retried after an ambiguous network failure.

## Out of scope

- Screen layout.
- Background socket subscriptions.
- Push notifications.
- Live Pusher latency claims.
