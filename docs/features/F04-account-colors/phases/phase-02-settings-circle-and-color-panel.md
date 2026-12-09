# F04 Phase 02: Settings: color circle and Color… panel

- **Status:** DONE
- **Spec:** docs/features/F04-account-colors/spec.md (v0.3)
- **Covers:** F04-AC2 (Settings half), F04-AC2b

## Objective
Let the user see and change each account's color in Settings > Accounts, through one color-panel helper used by the button and the context menu.

## Prerequisites
- Phase 01 DONE (gates green).
- `AccountStore.color(for:)` and `setColor(_:for:)` exist.

## Scope
### In scope
- `Views/AccountColorPanel.swift` (new, `@MainActor`): wraps `NSColorPanel.shared`. `present(accountID:store:)` sets `showsAlpha = false` and `color` to the account's current color first, then target/action, then `orderFront`. The action calls `store.setColor` for the attached account. `detach()` clears target/action. It detaches when the panel closes, and `closePanel()` closes it.
- `SettingsView.swift` `AccountSettings`: a "Color…" button next to "Make Default" for the selected account, and a "Color…" item in `menu(for:)` that selects that account and presents the panel for it. Selection change: detach only if the new selection is not the panel's account. `AccountSettings` `.onDisappear`: detach and close the panel.
- `AccountRow`: a small color circle before the email (reads `AccountStore.color(for:)`), hidden from VoiceOver.
- Strings in `Localizable.xcstrings` ("Color…").

### NOT in scope (do not implement)
- List bars, header pill, `MailHub.color(for:)` (phases 03 and 04).
- Swatch popover, reset button, SwiftUI `ColorPicker`.

## Acceptance criteria
- [x] **F04-AC2** GIVEN the panel helper attached to account A WHEN the panel color changes THEN A's stored color changes and no other account's does → `AccountColorPanelTests/changesOnlyAttachedAccount`
- [x] **F04-AC2b** GIVEN the helper attached to A WHEN `detach()` runs (selection moved to B, or Settings closed) and the panel color changes THEN no account's color changes; WHEN the new selection equals the attached account THEN it stays attached → `AccountColorPanelTests/detachRules`
- [x] **F04-AC2** (manual) circle on each row; button and context menu both open the panel; live update of the circle → manual checks below
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Views/AccountColorPanel.swift` — helper (exists: no (new))
- `Postie/Views/SettingsView.swift` — circle, button, menu item, detach rules (exists: yes)
- `Postie/Localizable.xcstrings` — strings (exists: yes)
- `Tests/AccountColorPanelTests.swift` — helper tests that call the action method directly, without opening a real panel (exists: no (new))

## Technical notes
- No repo precedent for `NSColorPanel`; keep the helper minimal and make the action a plain method so tests call it without AppKit UI.
- Button row is `SettingsView.swift:68-82`; `menu(for:)` at line ~99; `.onChange(of: accounts.accounts)` at line ~84 is the pattern for selection reactions.
- Right-clicking an unselected row: set `selection` then present; the `.onChange(of: selection)` handler must not detach the panel for its own account (compare account IDs).
- `NSColorPanel` is shared: set its color before attaching target/action so the echo does not overwrite the account's color.

## Manual checks
1. Settings > Accounts: each row shows a circle. Click Color… with an account selected: panel opens at that color; dragging updates the circle live without jitter.
2. Right-click an unselected row > Color…, drag: that row's color changes.
3. With the panel open, select another account and drag: no account's color changes.
4. Close Settings with the panel open: the panel closes.

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->
- `AccountColorPanel` exposes `attach(accountID:store:)` (no AppKit) so tests skip the real panel; `present` calls it. `selectionChanged(to:)` holds the detach rule.
- Needed `import SwiftUI` (not AppKit) in the helper: MemberImportVisibility for `AccountColor(Color)` and `NSColor(Color)`.
- AC2b logic was written with AC2; its test passed first time, checked non-vacuous by breaking `selectionChanged` (test failed), then restored.
- Manual checks 1-4 confirmed by Adam on 2026-12-09.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
