# Parent handoff — rebuild under release bundle ID

**From:** side chat (bundle ID alignment)  
**When:** after iOS Pusher client work completes  
**Status:** **DONE** (2026-07-30T16:48+05:30)

## Already done
- Local iOS project realigned to **`com.eshabhoon.fairshare`**
- Files: `apps/ios/project.yml`, regenerated `BillBandit.xcodeproj`, `scripts/release-factory/release-prove.mjs`

## Completed (this run)
1. Waited for Pusher client: `SettlementPusherRealtimeClient.swift` + `PusherSwift` present in `apps/ios`.
2. Built BillBandit Debug with `API_BASE_URL=http://127.0.0.1:3000` via xcodebuild (derived data: `.scratch/ios-derived-data`).
3. Installed + launched on Ticket 13 simulators:
   - User A — iPhone 17 `3D6F65CE-C50F-4CE5-BDA3-5B314314FB34`
   - User B — iPhone 17 Pro `87C52D22-6951-4795-ADDD-2FAC058A8CF2`
4. Confirmed installed bundle id **`com.eshabhoon.fairshare`** (not `com.esha.fareshare`) on both; `com.esha.fareshare` uninstalled/absent.
5. Dev server restarted (`npm run dev` with `.env`); health 200.
6. Login state: both simulators signed in on TRIPS showing **Ticket13-live-test** (sessions survived on `com.eshabhoon.fairshare` install).
7. Simulators left booted (no `stop-all-simulator-servers`).

## Parent next
- Finish Ticket 13 visible-client 3s Pusher render check on these installs (now with real Pusher client).

User intent: release identity = Goa-tested TestFlight app (`com.eshabhoon.fairshare`).
