#!/usr/bin/env bash
# Ticket 12 local verification harness (Lane D).
# Run after tickets 01–11 are complete. Does not require live Pusher credentials.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

echo "== Ticket 12 local sign-off harness =="
echo "branch: $(git -C "$ROOT/../.." branch --show-current 2>/dev/null || echo unknown)"
echo "time: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
echo

echo ">> prisma generate"
npx prisma generate

echo ">> typecheck"
npm run typecheck

echo ">> settlement contract tests"
npm run test:settlement

echo
echo "PASS: web settlement contract checks"
echo "NOTE: iPhone focused XCTest and simulator flows require a booted simulator UDID."
echo "      Run disk-preflight + xctest-focused separately when Ticket 11 evidence is needed."
