# Lock the shared settlement contract

Type: grilling
Status: resolved
Blocked by:

## Question

What contract must the shared API and active iPhone Settle Up screen implement?

## Answer

Implement Settle Up as a versioned, server-authoritative bookkeeping workflow.

Every active group member can view the complete open plan and Settled history. A departed participant with an unsettled position retains limited access to their own transfers and history until zero.

Only a transfer payer or recipient can settle or reverse that transfer. An unrelated `ADMIN` remains view-only. Either participant can settle the complete transfer immediately. No approval, partial amount, or Settle All exists.

Every group has `Simplify debts`, enabled by default. Only an active `ADMIN` can change it. Simplified mode uses deterministic Splitwise-style net-balance matching that reduces transfers without promising a mathematical global minimum. Direct mode shows remaining pairwise obligations.

Each settlement stores an immutable allocation snapshot against the obligations it satisfies. A prior simplified payment therefore remains honored when simplification is disabled. Expense edits reconcile against the snapshot without resurrecting paid debt.

Settlement records are immutable. The server creates their timestamps. Reversal appends an immutable event and retains the original record.

The REST API is authoritative. Plan-affecting commands advance a group settlement version. Canonical writes require an expected version and idempotency key. Stale writes return refreshed state and require confirmation again.

The active screen uses one authenticated private Pusher channel while visible. Its payload contains only event type, group ID, record ID, and version. A durable outbox recovers failed publication.

If realtime is unavailable, Settle Up remains usable through REST refresh and ten-second polling while visible. Stale or reconnecting state disables writes until authoritative synchronization finishes.

Settled contains settlements and reversals only. It initially loads 20 items and paginates by 20. The latest simplification-setting change appears beside the toggle.

[Canonical specification](../spec.md)

[Delivery plan](../spec.md#delivery-plan)

## Comments

- This ticket records the completed Batch Grill decision.
- It is not an implementation ticket.
- The delivery dependency graph is not the Wayfinder frontier.
- No implementation, deployment, or release completion is claimed.
