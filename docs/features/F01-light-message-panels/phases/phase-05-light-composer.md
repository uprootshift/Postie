# F01 Phase 05: Light composer window

- **Status:** DONE
- **Spec:** docs/features/F01-light-message-panels/spec.md (v0.4)
- **Covers:** F01-AC9

## Objective
The "New message" composer window renders light when the setting is on, whatever the system appearance.

## Prerequisites
- Phase 01 DONE (setting and `LightPanelAppearance` exist). Independent of phases 02-04.

## Scope
### In scope
- Composer window content and window appearance forced light when on; system when off; live when toggled with a composer open.
- Applies to new message, reply, forward and existing drafts (all use the one composer window group).

### NOT in scope (do not implement)
- Changing composer content, editor behaviour, or the Settings window.

## Acceptance criteria
- [x] **F01-AC9** GIVEN setting on, dark system WHEN a composer opens THEN window, fields and editor are light; setting off or light system: unchanged; live toggle keeps draft text → `LightPanelAppearanceTests.composerIsLight` plus manual check

## Files to create/modify
- `Postie/PostieApp.swift` — composer `WindowGroup` (line ~63) (exists: yes)
- `Postie/Views/LightPanelAppearance.swift` — reuse or add a window-level variant (exists: yes)
- `Tests/LightPanelAppearanceTests.swift` — AC9 test (exists: yes)

## Manual checks
1. System Dark, setting on: new message (⌘N), reply, forward and open a draft: all light.
2. With a composer open, toggle the setting: it updates, typed text kept.
3. Setting off: composer follows the system. Turn the setting off afterwards.

## Notes (written during the build)
- `ComposerAppearance` (in `LightPanelAppearance.swift`) sets `preferredColorScheme`, the colour-scheme environment and `window.appearance`. The AppKit value alone left the To/Subject/From header dark in the real `WindowGroup` window (hosted tests could not reproduce it), so `preferredColorScheme(.light)` was added.
- Verifier: PHASE COMPLETE on the first commit (automated). Manual checks confirmed by Adam 2026-12-09 after the header fix (new message, reply, draft, live toggle, setting off). The header-fix commit was not re-verified separately.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
