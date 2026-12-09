# F04: Account colors

- **Status:** SHIPPED
- **Version:** v0.3
- **Owner:** Adam Morris
- **Branch:** feature/F04-account-colors (from `dev`, which includes F03)
- **Related:** fork-only (no upstream PR). Touches the account list in Settings, `MailThreadRow`, `ConversationHeaderView`. Critique: `critique.md` (rounds 1 and 2).

## 1. Problem and outcome
- **User story:** As a Postie user with three accounts, I want each account to have a color so that I can tell at a glance which account a message belongs to.
- **Why now:** The merged list shows no account; only VoiceOver and the detail header's "Account: email" line say which account a thread is in.
- **Success looks like:** With 2+ accounts, every list row has a thin colored bar on its left, the detail header's "Account: <email>" sits in a pill of that color, and the color is set in Settings > Accounts.

## 2. Scope
### In scope
- Each account has a color. Palette (in order): #E5484D red, #F2A33A orange, #3FA34D green, #2F80ED blue, #8E5BD9 purple, #14A3A3 teal, #D6559B pink, #8C7A5B brown. The account at index `i` in the order added (`accounts` is sorted by `addedAt`) takes the first palette color no other account uses; when all are taken, `palette[i % palette.count]`. Repeated colors beyond eight accounts are fine; the user can change any of them. Existing accounts get theirs on first launch after this change, in the order added. Stored on this Mac in `UserDefaults` as `#RRGGBB` keyed by account ID (as the default account is); removed with the account. A malformed or missing stored value counts as missing and is reassigned.
- Settings > Accounts: a "Color…" button next to "Make Default" in the bottom button row (selected account) and a "Color…" item in the row's context menu (that row's account, which also selects it). Both open the shared system color panel (`NSColorPanel`, no opacity) through one small helper that points the panel at one account; changes apply live. The helper detaches (no further changes) when the panel closes, when the selection changes to an account other than the panel's, or when the Settings view disappears (window closed or tab switched); in the last case the panel is also closed. Choosing "Color…" on an unselected row selects it and keeps the panel attached to it. Each account row shows a small color circle before the email (reads `AccountStore.color(for:)` directly).
- Picked colors are converted with `NSColor(color).usingColorSpace(.sRGB)`, each component clamped to 0...1, stored as 8-bit.
- Message list: with 2+ accounts (same `hasMultipleAccounts` rule as the existing Account line), each row has a vertical bar 8 pt wide in its account's color, drawn as a `.background(alignment: .leading)` of the padded row content so it never changes the measured row height. Row content gets extra leading padding (bar width + 4 pt) only when a bar is shown. The padding and the bar go between `.padding(.vertical, 6)` and `.fixedSize` in `MailThreadRow`. The bar is on read and unread rows alike. The bar is 8 pt wide and flush with the pane's leading edge; on the selected row it covers the highlight pill's edge, so no outline is drawn (dropped by Adam, 2026-12-09). With one account: no bar, no padding, layout unchanged.
- Detail header: with 2+ accounts, "Account: <email>" is drawn in a capsule filled with the account color; its text is black or white, whichever has the higher WCAG contrast. Shown for every folder that shows the Account line today, including Drafts and Outbox. Data path: `GmailConversationView` reads `hub.color(for:)` next to `email(for:)` and passes it through `ThreadDetailView` (gated by `showsAccountContext`).
- VoiceOver is unchanged; the color is never the only cue.

### Non-goals (explicitly NOT doing)
- Color anywhere outside the list bar, the header pill and Settings > Accounts (not sidebar, composer, From picker, notices, Outbox banner, search, menu bar, notifications or Dock badge).
- Syncing colors across Macs, reading Gmail label colors, filtering by color.
- Tinting the whole row, or the Account line when there is only one account.
- A swatch popover or a "reset to automatic" button.
- Changing the existing "Default" badge.

## 3. Acceptance criteria
**F04-AC1: Automatic distinct colors**
- GIVEN three accounts with no stored colors, or a third account being added
- WHEN the app starts or the account is added
- THEN each gets a different palette color in the order added (the account at index `i` takes the first unused color; with more accounts than palette colors, `palette[i % palette.count]`), and the same colors are there after a relaunch

**F04-AC2: Pick a color in Settings**
- GIVEN an account in Settings > Accounts
- WHEN the user chooses "Color…" (button on the selected account, or the row's context menu) and picks a color in the color panel
- THEN that account's color changes at once in its settings circle, the list bars and the header pill, and persists across relaunch

**F04-AC2b: Panel follows only its account (edge case)**
- GIVEN the color panel is open for account A
- WHEN the user selects account B in Settings (or closes Settings) and then changes the panel color
- THEN neither A's nor B's color changes; the panel edits nothing until "Color…" is chosen again, and closing Settings closes the panel

**F04-AC3: List bar**
- GIVEN 2+ accounts, and rows from two of them (read, unread and selected)
- WHEN the list is shown
- THEN every row shows a bar in its own account's color, also on the selected row; with one account no bar is shown and the row layout is unchanged

**F04-AC4: Header pill with readable text**
- GIVEN 2+ accounts and a thread open from an account, in any folder including Drafts and Outbox
- WHEN the detail header shows "Account: <email>"
- THEN it is inside a capsule of the account's color, with black text on light colors and white on dark ones (contrast at least 4.5:1 for any color)

**F04-AC5: Removing and reconnecting (edge case)**
- GIVEN an account with a custom color
- WHEN it is removed (including a removal whose Keychain delete fails), or reconnected after "Needs sign-in"
- THEN a successful removal deletes its stored color (a re-added account gets a fresh one); a failed removal keeps it; reconnecting keeps it

## 4. Approach (fit with the existing code)
- **Design:** `AccountStore` (`Gmail/AccountStore.swift`) keeps an observed `private(set) var colors: [String: AccountColor]`, loaded from `defaults` (new key beside `defaultAccountKey`) in `init` like `storedDefaultID`; every assignment, `setColor` and removal updates both, so SwiftUI redraws live. API: `color(for:) -> AccountColor?` (reads `colors`), `setColor(_:for:)` (ignores IDs not in `accounts`, like `setDefault`), assignment in `restore()` and `accept()` for accounts lacking one, and deletion in `remove(_:)` after the vault delete succeeds. `AccountColor` is a new `Sendable` value (sRGB components, `#RRGGBB` parse/format, `Color` conversion, `contrastingTextColor` from WCAG relative luminance on gamma-decoded components) plus the palette and a pure `static func automatic(index:used:)` for the assignment rule. `MailHub.color(for accountID:) -> Color?` next to `email(for:)` (`Gmail/MailHub.swift:555`), nil unless `hasMultipleAccounts` (line 511). `AccountColorPanel` (new, `@MainActor`, `NSColorPanel.shared` target/action) is the one helper behind the button and the context-menu item; no repo precedent, so keep it minimal. Opening order: set `showsAlpha = false` and `color` to the account's current color, then target/action, then `orderFront`.
- **UI:** `ConversationListView` passes `accountColor:` to `MailThreadRow` (like `accountEmail:`, line 64). `ConversationHeaderView` wraps the Account text in a `Capsule` background. `SettingsView.swift`: `AccountRow` gets the circle; the button row and `menu(for:)` get "Color…".
- **Impacted code:** `Gmail/AccountStore.swift`, `Gmail/MailHub.swift`, `Models/AccountColor.swift` (new), `Views/AccountColorPanel.swift` (new), `Views/MailComponents.swift`, `Views/ConversationListView.swift`, `Views/ConversationDetailView.swift`, `Views/ThreadDetailView.swift`, `Views/ConversationHeaderView.swift`, `Views/SettingsView.swift`, `Localizable.xcstrings`, tests `Tests/AccountColorTests.swift` (new), `Tests/AccountStoreTests.swift` (incl. a small `FailingDeleteVault` wrapping `MemoryAccountVault`, whose `delete` throws), `Tests/MailHubTests.swift`. Tests and the debug harness that build an `AccountStore` on `.standard` defaults will write harmless color keys; accepted.
- **Data / contracts:** one `UserDefaults` dictionary, account ID → `#RRGGBB`; no schema or vault change.
- **Dependencies:** none.
- **Alternatives considered:** color in `StoredAccount`/Keychain (vault migration for a cosmetic setting); SwiftUI `ColorPicker` (a color well, cannot sit in a context menu, shares the panel across selection changes); a swatch popover (limits choice).

## 5. Norms and safeguards
- **Conventions:** copy the nearest pattern (CLAUDE.md); `String(localized:)`; never log addresses.
- **Security / privacy:** nothing leaves the Mac; no new permissions.
- **Performance:** a color change redraws the list; dragging in the panel stays responsive with 200+ rows (manual).
- **Upstream fit:** fork-only.

## 6. Verification matrix

| AC | Verification | Test / check | Runs in |
|---|---|---|---|
| F04-AC1 | Unit test | `AccountColorTests/automaticAssignment` (pure rule, incl. more than eight), `AccountStoreTests/colorsAssignedDistinctAndPersisted` (restore, `addAccount`, malformed value) | phase gate |
| F04-AC2 | Unit test + manual | `AccountStoreTests/setColorPersists`, `AccountColorTests/hexRoundTripAndClamp`; manual: button and context menu, live update | phase gate, ship |
| F04-AC2b | Manual | steps 3 and 3b | ship |
| F04-AC3 | Unit test + manual | `MailHubTests/accountColorOnlyWithMultipleAccounts`; manual: bars, selected row, row height unchanged | phase gate, ship |
| F04-AC4 | Unit test + manual | `AccountColorTests/contrastingTextMeetsRatio` (sweep, ≥ 4.5:1); manual: pill in Inbox, Drafts, Outbox | phase gate, ship |
| F04-AC5 | Unit test | `AccountStoreTests/removeClearsColorReconnectKeepsIt` (incl. failed vault delete) | phase gate |

Manual steps (real app, 2+ accounts): 1. Settings > Accounts: circles on rows. 2. Click Color… with an account selected, then right-click another row > Color…; pick very light and very dark colors; pill text stays readable; dragging does not jitter. 2b. Right-click an unselected row > Color…, drag: that row's color changes. 3. With the panel open, select another account, drag the color: no account's color changes. 3b. Close Settings with the panel open: the panel closes. 4. Inbox (also right after a second account connects): bar on every row incl. the selected one, text shifted equally on all rows; run `ConversationListLayoutTests`. 5. Open threads in Inbox, Drafts and Outbox: pill matches. 6. Drag in the panel with 200+ rows: list stays responsive.

## 7. Open questions
- [ ] Bar width: 4 pt assumed (Airmail's is about 5 to 10 px). Adjust after seeing it. (Adam, row phase)
- [ ] Palette hex values are a first guess; tweak after seeing them. (Adam)

## 8. Decision log
- 2026-12-09 v0.1: initial draft. Adam: auto-assigned palette colors, system color panel, bar and pill only with 2+ accounts, bar on every row and visible when selected.
- 2026-12-09 v0.2: after critique round 1. Adam: "Color…" in both the context menu and the bottom button row (one `NSColorPanel` helper serves both); white outline on the bar for the selected row; pill also in Drafts and Outbox. Added palette and cycling rule, sRGB conversion, bar as leading background, AC2b, remove-failure case, catch-all non-goal.
- 2026-12-09 v0.3: after critique round 2. Adam: the color panel stops editing and closes when Settings closes; repeated colors are fine with any number of accounts. Added observed `colors` mirror, detach-by-account rule, index-based assignment function, open order, `FailingDeleteVault`, padding order, guarded `setColor`.
- 2026-12-09 v0.3 APPROVED by Adam. Critique round 2 was READY WITH CAVEATS; the caveats are in v0.3; further critique waived.

## Shipped
**What changed (user terms):** Each account has a color (auto-assigned from an 8-color palette, changeable in Settings > Accounts via "Color…" button or row context menu, using the system color panel). With 2+ accounts, every message-list row has an 8 pt bar in its account's color, flush with the pane's leading edge, and the detail header's "Account: <email>" sits in a capsule of that color with black or white text for readability. With one account nothing changes.

| AC | Verified by |
|---|---|
| F04-AC1 | `AccountColorTests/automaticAssignment`, `AccountStoreTests/colorsAssignedDistinctAndPersisted` |
| F04-AC2 | `AccountStoreTests/setColorPersists`, `AccountColorTests/hexRoundTripAndClamp`; manual (button, context menu, live update) |
| F04-AC2b | `AccountColorPanelTests`; manual steps 3, 3b |
| F04-AC3 | `MailHubTests/accountColorOnlyWithMultipleAccounts`; manual (bars, selected row) |
| F04-AC4 | `AccountColorTests/contrastingTextMeetsRatio`; manual (Inbox, Drafts, Outbox) |
| F04-AC5 | `AccountStoreTests/removeClearsColorReconnectKeepsIt` |

**Manual checks:** spec steps 1-6 (incl. 2b, 3b, 200+ row drag) confirmed by Adam, 2026-12-09. Verifier (feature mode): COMPLETE. Gate: only the two baseline failures red.
**Deviations:** bar widened from 4 to 8 pt and the selected-row outline dropped (bar covers the highlight pill).
