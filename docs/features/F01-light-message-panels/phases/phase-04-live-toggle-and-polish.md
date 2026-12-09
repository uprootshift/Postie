# F01 Phase 04: Live toggle, light system, polish

- **Status:** DONE
- **Spec:** docs/features/F01-light-message-panels/spec.md (v0.3)
- **Covers:** F01-AC6, F01-AC7

## Objective
Show that toggling the setting is immediate and non-disruptive, that a light system is unaffected, and tidy up.

## Prerequisites
- Phases 01 and 03 DONE (02 DONE or skipped by Adam).

## Scope
### In scope
- Toggling applies at once: no `hub.refresh()`, selection and open conversation kept, panel B scroll kept (stable view structure).
- Light system: toggling changes nothing visible.
- Cleanup of anything flagged in earlier Notes; README mention of the setting if appropriate.

### NOT in scope (do not implement)
- Keeping message bodies' quoted-text expansion or panel C scroll across a toggle.

## Acceptance criteria
- [x] **F01-AC6** GIVEN a conversation selected WHEN the setting is toggled on then off THEN appearance changes immediately, selection and `mailboxVersion` are unchanged, no refresh happens → `LightPanelAppearanceTests.toggleKeepsSelection`
- [x] **F01-AC6b** panel B scroll position kept across toggle → manual check
- [x] **F01-AC7** GIVEN system Light WHEN the setting is toggled THEN nothing visibly changes → manual check
- [x] Phase gate green

## Files to create/modify
- `Tests/LightPanelAppearanceTests.swift` — AC6 test (exists: no (new in phase 01))
- `Postie/Views/LightPanelAppearance.swift` — fix structure if a toggle rebuilds views (exists: no (new in phase 01))
- `README.md` — one line on the setting, optional (exists: yes)

## Technical notes
- A hosted test can flip the value in the injected `UserDefaults` suite and assert selection and `mailboxVersion` are unchanged.

## Manual checks
1. `-PostieSelectionRegression`, Dark, scroll the list, open a thread, toggle the setting off and on → appearance changes at once, selection and open thread kept, list scroll kept.
2. System Light, toggle → no change.
3. Turn the setting off afterwards.

## Notes (written during the build)
- AC6 passed on first run (characterization: view structure was already stable). Mutation check (`.id(isOn)` in `LightPanelAppearance`) turned it red, then reverted. Hosted test cannot see scroll position, so AC6b rests on the manual check.
- Verifier: PHASE COMPLETE for automated scope. Manual checks (live toggle with selection/scroll kept; system Light no change) confirmed by Adam 2026-12-09.
- Gate: Build ok; Test (all) red only for the two baseline failures. README line added.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
