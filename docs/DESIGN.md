# Design system

The feel: a **playful but trustworthy trip ledger**. Warm, clever, slightly
mischievous; never corporate fintech, never a spreadsheet, never shady.

## Surfaces

- **Cobalt table** — screens sit on cobalt blue (`BBColor.cobalt`,
  #1D3FBF; deep variant #122A8D for nav bars).
- **Cream receipts** — content lives on warm cream cards
  (`ReceiptCard`, #FBF4E4) with perforated top/bottom edges, ruled
  dividers (#CDBFA0), and a soft paper shadow.
- **Ink** — near-black ink for amounts (#201D17), faded ink for metadata,
  ballpoint blue (#192E80) for handwritten entries.
- **Stamps** — stamp red (#C24B33) for FINALIZED/owes, ledger green
  (#3E7C4F) for ALL SQUARE/gets-back, seal gold (#D9A441) for guest badges
  and flourishes.

The app is **light-first**: the color scheme is locked to light so the
receipt warmth survives any system setting. A tuned dark variant (dimmed
cream, deeper cobalt) is a welcome follow-up — don't ship inverted cream.

## Typography — three voices, all iOS system-installed

| Voice | Font | Used for |
|---|---|---|
| Primary | SF Pro (system) | navigation, buttons, totals, balances, dense rows — anything that must be effortlessly readable. Amounts use monospaced digits. |
| Typewriter | American Typewriter | receipt metadata only: section headers, stamps, tags, short labels (`receiptLabelStyle()`: tracked out, uppercased) |
| Handwritten | Noteworthy | **user-entered content only**: trip names, destinations, expense titles, notes, nicknames, code entry — via `HandwrittenTextField` / `HandwrittenTextEditor` |

Rules:

- Handwritten never appears on buttons, totals, legal text, dense tables,
  or long paragraphs.
- Every font is registered with `relativeTo:` so Dynamic Type scales it.
- No bundled fonts → no licensing burden. To upgrade to a custom
  handwriting font later (e.g. Caveat, SIL OFL): add the `.ttf` to the app
  folder, list it under `UIAppFonts` in `Info.plist`, change
  `BBFont.handwrittenFontName`, and record the license in this file.

## Components (`DesignSystem/Components`)

`ReceiptCard` (perforated cream card) · `ReceiptFormSection` (typewriter
header + ruled line) · `BBPrimaryButtonStyle` / `BBSecondaryButtonStyle`
(paper + cobalt palettes) · `StampBadge` (angled rubber stamp) ·
`MembershipBadge` (guest / invited / left-trip) · `ParticipantChip` ·
`InitialsAvatar` · `AmountRow` (dotted leader + monospaced amount) ·
`FriendRow` · `BalanceRow` · `SettlementRow` · `BBEmptyState` (raccoon +
warm copy) · `RaccoonMascot` (drawn in code) · `HandwrittenTextField` /
`HandwrittenTextEditor` · `QRCodeCard` (Core Image QR + copy/share) ·
`InviteLinkCard` · `FriendCodeCard`.

Every component has a SwiftUI preview with realistic sample data.

## The raccoon

The old fairshare repo contained **no mascot assets** (it was a teal
Splitwise-style web app), so the reformed raccoon is drawn in code
(`RaccoonMascot`) — round face, bandit mask, honest eyes. He supports the
experience (welcome screen, empty states, final bill corner, about card) and
must never crowd the actual numbers. Replacing him with commissioned artwork
is a drop-in change inside one view.

## Spacing & shape

4/8/16/24/32 spacing scale. Receipts use small radii (6) — paper, not
pill. Buttons are rounder (14). Chips 10. One soft shadow token for paper.

## Voice & copy

Warm, brief, a little cheeky, never sarcastic about money owed. Errors say
what happened and what to do next ("Couldn't reach the ledger in the cloud.
Check your connection and try again."). Empty states get one raccoon line.
Never use placeholder-ese ("An error occurred").
