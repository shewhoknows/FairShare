# BillBandit 🦝

**The trip ledger that keeps everyone honest.**

BillBandit is a native iOS travel expense splitter. Create trips, rope in
your friends, jot down every shared expense, and let the reformed raccoon
tally who owes whom — down to the last paisa.

Cobalt-blue tables, warm cream receipts, typewriter stamps, and handwritten
entries: a playful but trustworthy trip ledger, not another spreadsheet.

---

## What it does

- **Trips** — create, edit, finalize (stamped + locked), reopen, delete.
  Each trip has a name, destination, dates, one currency, and real people.
- **People, not strings** — participants are the signed-in user, saved
  friends, invited people (shown as *invited*), or clearly-badged guests.
- **Friends** — search your friends, look people up by email, invite by
  name/email/phone, add by friend code, show/copy/share your own code as
  text or QR.
- **Trip invite links** — `https://billbandit.app/join/TR-XXXX-XXXX` (and
  `billbandit://join/…`), shareable via the share sheet, joinable by paste,
  deep link, or code entry.
- **Expenses** — title, amount, payer, date, category, notes, included
  people, and five split methods: equal, exact amounts, percentages,
  shares, payer-only. The payer doesn't have to be in the split.
- **Ledger** — a living receipt: every line, who paid, per-day grouping,
  totals, edit/delete with recomputation.
- **Balances & settlement** — exact integer arithmetic in minor units,
  deterministic rounding, nets that always sum to zero, and a greedy
  simplified plan ("Arjun pays Priya ₹1,250").
- **Final bill** — a satisfying, shareable stamped summary.

## Tech at a glance

| | |
|---|---|
| UI | SwiftUI, iOS 17+, design-token system, previews everywhere |
| Architecture | Domain / Data / Features / DesignSystem; logic lives in tested services, not views |
| Auth | Sign in with Apple (dev mode bypass for previews/simulator) |
| Backend | Repository protocols; CloudKit implementation + seeded in-memory mock for dev/previews/tests |
| Money | Integer minor units (`Money`), largest-remainder rounding, INR-first |
| Tests | Split engine, settlement, money, codes, links, validator, mock backend flows |
| Dependencies | **None.** Apple frameworks only |

## Getting started

```bash
open BillBandit.xcodeproj   # Xcode 16+
```

Select the **BillBandit** scheme, pick an iOS 17+ simulator, run. Debug
builds start in **development mode**: tap *"Continue in development mode"*
on the welcome screen to use seeded sample data (trips, friends, expenses) —
no Apple ID, no iCloud, no configuration.

To run the app against live CloudKit sync, follow
[docs/BACKEND_SETUP.md](docs/BACKEND_SETUP.md).

### Running tests

In Xcode: `⌘U`. Or without Xcode (the domain/data core is a Swift package):

```bash
swift test   # runs on macOS or Linux
```

## Documentation

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — layers, data flow, why views stay dumb
- [docs/BACKEND_SETUP.md](docs/BACKEND_SETUP.md) — CloudKit container, schema, indexes, Sign in with Apple
- [docs/DESIGN.md](docs/DESIGN.md) — palette, typography (incl. handwritten-font policy), components

## Project layout

```
BillBandit.xcodeproj        Xcode 16 project (file-system-synchronized)
Package.swift               builds Domain+Data as BillBanditCore for CLI/CI tests
BillBandit/
  App/                      entry point, session, DI container, deep links
  Domain/                   models + engines (split, settlement, codes, links)
  Data/                     repository protocols, CloudKit backend, mock backend
  DesignSystem/             colors, typography, receipt components
  Features/                 one folder per screen area (Trips, Friends, …)
BillBanditTests/            unit tests for the whole domain core
```
