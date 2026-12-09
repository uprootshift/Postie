# F04: Account colors

- **Status:** DRAFT
- **Version:** v0.1
- **Owner:** Adam Morris
- **Branch:** feature/F04-account-colors (from `dev`, which includes F03)
- **Related:** fork-only (no upstream PR). Touches the account list in Settings, `MailThreadRow`, `ConversationHeaderView`.

## 1. Problem and outcome
- **User story:** As a Postie user with three accounts, I want each account to have a color so that I can tell at a glance which account a message belongs to.
- **Why now:** The merged list shows no account; only VoiceOver and the detail header's "Account: email" line say which account a thread is in.
- **Success looks like:** With 2+ accounts, every list row has a thin colored bar on its left, the detail header's "Account: <email>" sits in a pill of that color, and the color is set in Settings > Accounts.

## 2. Scope
### In scope
- Each account has a color. A new account gets the first palette color no other connected account uses (cycling when all are taken); existing accounts get theirs on first launch after this change, in the order added. The choice is stored on this Mac (`UserDefaults`, keyed by account ID, as the default account already is) and removed with the account.
- Settings > Accounts: a "Color" button next to "Make Default" (shown for the selected account, also in the row's context menu) opens the system color panel; changes apply live. Each account row shows a small color circle before the email.
- Message list: with 2+ connected accounts, each row has a vertical bar (about 4 pt wide, full row height, left edge) in its account's color, on read and unread rows alike and visible on the selected row. With one account, no bar.
- Detail header: with 2+ accounts, "Account: <email>" is drawn in a capsule filled with the account color; its text is black or white, whichever has the higher contrast against that color.
- VoiceOver is unchanged (the row and header already speak the account); the color is never the only cue.

### Non-goals (explicitly NOT doing)
- Per-account colors in the sidebar, composer, notifications or Dock badge.
- Syncing colors across Macs, or reading Gmail's own label colors.
- Tinting the whole row, or the Account line when there is only one account.
- A curated swatch popover or a "reset to automatic" button.
- Changing the existing "Default" badge in the account row.

## 3. Acceptance criteria
**F04-AC1: Automatic distinct colors**
- GIVEN three accounts are connected with no stored colors
- WHEN the app starts (or a third account is added)
- THEN each account has a different color, assigned in the order added, and the same colors are there after a relaunch

**F04-AC2: Pick a color in Settings**
- GIVEN an account is selected in Settings > Accounts
- WHEN the user clicks "Color" and chooses a color in the system color panel
- THEN that account's color changes at once in its settings row circle, in the list bars and in the header pill, and persists across relaunch

**F04-AC3: List bar**
- GIVEN 2+ accounts, and rows from two of them (one read, one unread, one selected)
- WHEN the list is shown
- THEN every row shows a bar in its own account's color; with one connected account no bar is shown and the row layout is unchanged

**F04-AC4: Header pill with readable text**
- GIVEN 2+ accounts and a thread open from an account
- WHEN the detail header shows "Account: <email>"
- THEN it is inside a capsule of the account's color, with black text on light colors and white text on dark ones (contrast ratio at least 4.5:1 for any chosen color, as chosen by the luminance rule)

**F04-AC5: Removing and reconnecting (edge case)**
- GIVEN an account with a custom color
- WHEN it is removed, or reconnected after "Needs sign-in"
- THEN removal deletes its stored color (a re-added account gets a fresh automatic one); reconnecting keeps the color

## 4. Approach (fit with the existing code)
- **Design:** `AccountStore` (`Gmail/AccountStore.swift`) holds `colors: [String: AccountColor]` persisted in `defaults` under a new key beside `defaultAccountKey`, with `color(for:)`, `setColor(_:for:)`, assignment in `restore()` and `accept()` for accounts lacking one, and deletion in `remove(_:)`. `AccountColor` is a small new `Sendable` value (sRGB components, hex string for storage, `Color` conversion, `contrastingTextColor` from WCAG relative luminance) plus the preset palette. `MailHub` gets `color(for accountID:) -> Color?` next to `email(for:)` (`Gmail/MailHub.swift:555`), nil with fewer than 2 accounts (`hasMultipleAccounts`, line 511).
- **UI:** `ConversationListView` passes `accountColor:` to `MailThreadRow` (like `accountEmail:` at line 64); the row draws the bar in an overlay/leading element that ignores selection prominence. `ConversationDetailView` passes the color to `ConversationHeaderView`, which wraps the Account text in a `Capsule` background. `SettingsView.swift`: `AccountRow` gets the circle; the `HStack` of buttons gets "Color", using `ColorPicker` (nearest: none in the repo; the system `ColorPicker` with `supportsOpacity: false`) bound to the store.
- **Impacted code:** `Gmail/AccountStore.swift`, `Gmail/MailHub.swift`, `Models/AccountColor.swift` (new), `Views/MailComponents.swift`, `Views/ConversationListView.swift`, `Views/ConversationDetailView.swift`, `Views/ThreadDetailView.swift`, `Views/ConversationHeaderView.swift`, `Views/SettingsView.swift`, `Localizable.xcstrings`, tests `Tests/AccountColorTests.swift` (new), `Tests/AccountStoreTests.swift`.
- **Data / contracts:** one `UserDefaults` dictionary of account ID → hex string; no schema or vault change (the Keychain vault stays credentials-only).
- **Dependencies:** none.
- **Alternatives considered:** storing the color in `StoredAccount`/Keychain (needs a vault migration for a cosmetic setting); a swatch popover (limits choice, the user asked for a picker).

## 5. Norms and safeguards
- **Conventions:** copy the nearest pattern (CLAUDE.md); `String(localized:)`; the existing `.contextMenu` and button row in `AccountSettings`. Never log addresses.
- **Security / privacy:** nothing leaves the Mac; no new permissions.
- **Performance budget:** row color lookup is a dictionary read; no extra work per row beyond it.
- **Upstream fit:** fork-only.

## 6. Verification matrix

| AC | Verification | Test / check | Runs in |
|---|---|---|---|
| F04-AC1 | Unit test | `AccountStoreTests/colorsAssignedDistinctAndPersisted` | phase gate |
| F04-AC2 | Unit test + manual | `AccountStoreTests/setColorPersists`; manual: Color button, live update | phase gate, ship |
| F04-AC3 | Unit test + manual | `MailHubTests/accountColorOnlyWithMultipleAccounts`; manual: bar on read/unread/selected rows | phase gate, ship |
| F04-AC4 | Unit test + manual | `AccountColorTests/contrastingTextMeetsRatio` (sweep of colors, ≥ 4.5:1); manual: pill look | phase gate, ship |
| F04-AC5 | Unit test | `AccountStoreTests/removeClearsColorReconnectKeepsIt` | phase gate |

Manual steps (`-PostieSelectionRegression` has one account; use the real app with 2+ accounts): 1. Settings > Accounts: each row shows a circle. 2. Select an account, click Color, pick a very light and a very dark color: pill text stays readable. 3. Inbox: bar on every row in its account's color, including the selected row. 4. Open a thread: "Account:" pill matches.

## 7. Open questions
- [ ] Bar width: 4 pt assumed (Airmail's is about 5 to 10 px). Adjust after seeing it. (Adam, phase with the row)
- [ ] The row bar and the existing unread dot both sit at the left; the bar is placed outside the dot. (best guess)

## 8. Decision log
- 2026-12-09 v0.1: initial draft. Adam: auto-assigned palette colors, system color panel, bar and pill only with 2+ accounts, bar on every row and visible when selected.
