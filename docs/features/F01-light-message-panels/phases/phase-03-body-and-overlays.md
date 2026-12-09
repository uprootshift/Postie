# F01 Phase 03: Message body and overlays light

- **Status:** DONE
- **Spec:** docs/features/F01-light-message-panels/spec.md (v0.3)
- **Covers:** F01-AC4, F01-AC5

## Objective
Prove HTML message bodies and the floating notices and banners render light inside the forced panels, and fix whatever does not.

## Prerequisites
- Phase 01 DONE (phase 02 was removed; the toolbar stays dark).

## Scope
### In scope
- HTML body has a light background and `color-scheme: light` when the setting is on and the window is dark.
- Undo and queued notices, error and outbox banners render light.

### NOT in scope (do not implement)
- A no-reload path for web views (accepted re-render). Toolbar changes.

## Acceptance criteria
- [x] **F01-AC4** GIVEN setting on, dark window WHEN an HTML message is opened THEN web view appearance is aqua and the document is `color-scheme: light` → `LightPanelAppearanceTests.htmlBodyIsLight`
- [x] **F01-AC5** GIVEN setting on, system dark WHEN an undo or queued notice or banner shows THEN it is light → manual check
- [x] Phase gate green

## Files to create/modify
- `Tests/LightPanelAppearanceTests.swift` — add AC4 test (exists: no (new in phase 01))
- `Postie/Views/HTMLMessageBody.swift` — only if the body does not follow the environment (lines ~8, ~26, ~251) (exists: yes)
- `Postie/Views/GmailInboxView.swift` — modifier placement so the status tray is covered (exists: yes)

## Technical notes
- `SelectionRegressionMail` has no HTML message: insert one with `insertConversation(_:)` (`Postie/Models/SelectionRegressionMail.swift:50`) with an `htmlBody`.
- `EmailHTMLTests` already covers `document(_, dark: false)`; don't duplicate it.

## Manual checks
1. `-PostieSelectionRegression`, system Dark, setting on. Archive the first row (⌃⌘A) → undo card is light with dark text.
2. Regression menu: Reject Next Archive or Trash, then archive → banner or notice is light.
3. Real account only: open an HTML newsletter → white background.

## Notes (written during the build)
- AC4 passed on first run: HTMLMessageBody follows the forced light colorScheme, so no production change. Tests host the body inside LightPanelAppearance in a dark window (plus a setting-off control).
- AC5 manual checks (undo card, rejected-archive banner, HTML newsletter) confirmed by Adam.
- If the build fails at CodeSign on PostieTests.xctest, delete it from DerivedData .../Postie.app/Contents/PlugIns and touch the test file.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
