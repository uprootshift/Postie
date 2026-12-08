# F01 Phase 01: Setting and light panels B and C (mechanism spike)

- **Status:** TODO
- **Spec:** docs/features/F01-light-message-panels/spec.md (v0.3)
- **Covers:** F01-AC1, F01-AC2, F01-AC3

## Objective
Add the setting and make the message list and message panel light while the sidebar stays with the system, choosing the mechanism by experiment because it is the riskiest unknown.

## Prerequisites
- Baseline: only the two known failures in CLAUDE.md are red.

## Scope
### In scope
- `SettingsKey.lightMessagePanels` (default false) and a literal-label `Toggle` in General settings ("Always show message list and messages in light mode").
- `LightPanelAppearance` view modifier with a stable view structure (no `if isOn` branching), applied to the content column (after its `.overlay`) and the detail column in `GmailInboxView`, never to the sidebar.
- Try the SwiftUI colour-scheme override first; if it doesn't reach the AppKit-backed list or leaks to the sidebar, use `NSAppearance(named: .aqua)` on the AppKit ancestors of the two columns (reset to `nil` when off). Record the choice in spec §8.
- Accessibility identifiers `mailboxSidebar` and `conversationDetail` (next to existing `conversationList`).
- Feasibility note for the toolbar (what, if anything, lightens it without affecting the sidebar). Write the finding in Notes; do not build it here.

### NOT in scope (do not implement)
- Toolbar change (phase 02), HTML body test and overlay checks (phase 03), live-toggle checks (phase 04).

## Acceptance criteria
- [ ] **F01-AC1** GIVEN no stored value WHEN a mailbox shows in a dark window THEN list and detail follow the dark window → `LightPanelAppearanceTests.defaultFollowsSystem`
- [ ] **F01-AC2** GIVEN setting on, dark window WHEN mailbox shows THEN list and detail are light → `LightPanelAppearanceTests.panelsAreLight`
- [ ] **F01-AC3** GIVEN setting on, dark window WHEN mailbox shows THEN sidebar stays dark → `LightPanelAppearanceTests.sidebarStaysSystem`
- [ ] Mechanism chosen and recorded in spec §8; toolbar finding in Notes
- [ ] Phase gate green (Build + Test; Lint none). Only the two known baseline failures may remain red.

## Files to create/modify
- `Postie/Views/SettingsView.swift` — key and toggle, next to `showsDockBadge` (exists: yes)
- `Postie/Views/GmailInboxView.swift` — `@AppStorage` and apply modifier to content and detail columns, lines ~47-63 (exists: yes)
- `Postie/Views/LightPanelAppearance.swift` — the modifier (exists: no (new))
- `Postie/Views/ConversationDetailView.swift` — `conversationDetail` identifier (exists: yes)
- `Postie/Views/MailComponents.swift` — `mailboxSidebar` identifier on `MailboxSidebar` (exists: yes)
- `Postie/Views/NativeListRowSizing.swift` — only if the AppKit route needs the table (exists: yes)
- `Tests/LightPanelAppearanceTests.swift` — new `@Suite(.serialized, .timeLimit(.minutes(1)))` (exists: no (new))

## Technical notes
- Test setup copied from `Tests/ConversationListLayoutTests.swift` (`SelectionRegressionMail().makeHub()`, `.defaultAppStorage(suite)`, `NSHostingView` in an `NSWindow`) with `window.appearance = NSAppearance(named: .darkAqua)`. Do not reuse its text-size wait loop; that test is a known failure.
- New project files are picked up automatically (the project uses file-system synchronized groups).
- Assertion style (`effectiveAppearance` vs rendered colour) is decided after the spike. If hosted tests fail only for environment reasons, the manual check decides.
- The sidebar staying with the system outranks a passing test.

## Manual checks
1. Debug build with `-PostieSelectionRegression`, system Dark, setting on → sidebar dark, list and detail light.

## Notes (written during the build)

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
