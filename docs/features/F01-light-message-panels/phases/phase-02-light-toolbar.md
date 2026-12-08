# F01 Phase 02: Light toolbar

- **Status:** TODO
- **Spec:** docs/features/F01-light-message-panels/spec.md (v0.3)
- **Covers:** F01-AC8

## Objective
Make toolbar buttons, title and search field legible over the light panels without changing the sidebar.

## Prerequisites
- Phase 01 DONE, with its toolbar finding in Notes.
- If phase 01 found the toolbar cannot go light without changing the sidebar: STOP and ask Adam (ship with a dark toolbar, or not ship). Do not proceed unprompted.

## Scope
### In scope
- Toolbar controls over panels B and C render light when the setting is on, reset when off.
- Use the mechanism found in phase 01 (for example colour-scheme on toolbar items or per-item appearance).

### NOT in scope (do not implement)
- Changing the sidebar, menus, alerts, popovers or the composer.

## Acceptance criteria
- [ ] **F01-AC8** GIVEN setting on, system dark WHEN a list and a message are shown THEN toolbar buttons, title and search field are legible over the light panels → manual check (no test can see glass legibility); plus `LightPanelAppearanceTests.sidebarStaysSystem` still green
- [ ] Phase gate green

## Files to create/modify
- `Postie/Views/GmailInboxView.swift` — toolbar (`.toolbar`, `.searchable`, lines ~65-67) (exists: yes)
- `Postie/Views/MailCommands.swift` — `MailToolbar` only if per-item changes are needed (exists: yes)
- `Postie/Views/LightPanelAppearance.swift` — extend if shared (exists: no (new in phase 01))

## Technical notes
- The toolbar is window-level and sits over panels B and C on macOS 26; the sidebar must not change.

## Manual checks
1. `-PostieSelectionRegression`, system Dark, setting on → toolbar buttons, title, search field legible; sidebar still dark.
2. Setting off → toolbar returns to dark.

## Notes (written during the build)

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
