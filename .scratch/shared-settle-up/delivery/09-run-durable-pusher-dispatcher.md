# Run the durable Pusher dispatcher

Status: complete

## Objective

Deliver privacy-limited private-group invalidations from the transactional outbox with durable recovery.

## Scope

- Add Pusher server configuration and a replaceable publishing adapter.
- Add exact private-channel authorization for active members and departed participants with an unsettled position.
- Start one DB-leased dispatcher from the existing Railway Next.js server process.
- Drain pending rows at startup and wake after successful commits.
- Run a short bounded periodic drain for missed wakeups.
- Recover expired leases and retry with bounded exponential backoff and jitter.
- Publish exactly event type, group ID, record ID, and version.
- Advertise degraded capability when Pusher is missing or unavailable.

## Dependencies

- [Add the versioned command core](04-add-versioned-command-core.md)
- [Add the atomic read and synchronization API](05-add-atomic-read-and-sync-api.md)
- [Add canonical mutation APIs](06-add-canonical-mutation-api.md)
- [Wire every version source](08-wire-all-version-sources.md)

## Acceptance criteria

- The business commit and outbox row are atomic.
- Publication is at least once and duplicate delivery has one observable client effect.
- Restart and provider failure retain pending rows.
- Missing configuration leaves REST and ten-second visible polling usable.
- A nonmember or zero-balance departed participant cannot authorize a channel.
- No financial data enters the event body or adapter logs.

## Verification

- Use a fake adapter to test commit-before-publish failure, expired lease, retry schedule, duplicate publish, and restart drain.
- Assert exact payload keys and sanitized errors.
- Test group-bound channel authorization for active, departed nonzero, departed zero, and nonmember callers.
- Test missing configuration and provider outage behavior without live credentials.

## Out of scope

- Live latency or provider claims.
- An external worker service.
- Push notifications.
