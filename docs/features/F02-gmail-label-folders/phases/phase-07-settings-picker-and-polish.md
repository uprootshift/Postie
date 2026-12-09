# F02 Phase 07: Settings picker, live sidebar and polish

- **Status:** DONE
- **Spec:** docs/features/F02-gmail-label-folders/spec.md (v0.4)
- **Covers:** F02-AC4b, F02-AC1c

## Objective
Add the picker in Settings, confirm the sidebar changes live, check the icons, and finish docs.

## Prerequisites
- Phase 06 DONE (gates green).
- `MailHub.setPinnedLabels` and `availableLabels` exist.

## Scope
### In scope
- A General settings section: the available labels with a pin toggle and a way to reorder pinned ones, written only through `hub.setPinnedLabels`. `SettingsView` already holds `hub`; pass it to `GeneralSettings`, including its `#Preview` (~line 172).
- Update `docs/ARCHITECTURE.md` (Mailbox now has `label(String)`, `GmailLabelListing`, pins) and note leftovers in `docs/FUTURE.md`.

### NOT in scope (do not implement)
- New behaviour in sync, cache or hub (done in phases 02-06).

## Acceptance criteria
- [x] **F02-AC4b** GIVEN the Debug harness with user labels available WHEN the user pins "Receipts" and a nested label, unpins "Community" and moves "Notes" above "Messages" in Settings THEN the sidebar updates without a restart (nested label titled with its full path), the choice survives relaunch, and system labels never appear in the picker → manual check below
- [x] **F02-AC1c** GIVEN no stored pins WHEN the app launches THEN the four label icons are the outline `bubble.left.and.bubble.right`, `wrench.and.screwdriver`, `person.2`, `note.text` and none looks filled → manual check below
- [x] `docs/ARCHITECTURE.md` updated; spec §7 icon question closed or amended with Adam's answer
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Views/SettingsView.swift` — picker section, hub parameter, preview (exists: yes)
- `docs/ARCHITECTURE.md` — current-state notes (exists: yes)
- `docs/FUTURE.md` — leftovers (exists: yes)

## Technical notes
- Settings UI is untested by the project (`ARCHITECTURE.md` "Fragile or untested"): keep the view thin; all logic is already unit-tested in phase 06.
- Reorder with the simplest control that works (for example `onMove` on the pinned list); do not build custom drag code.
- The harness has no real Gmail labels: for the picker check, the fixture may need a few user labels. If adding them needs a file outside this list (`SelectionRegressionMail.swift`), ask or log to `docs/FUTURE.md`.

## Manual checks
1. Launch with `-PostieSelectionRegression`, no stored pins: sidebar shows Inbox, Drafts, Outbox, Sent, Archive, Junk, Trash, then four label rows with outline icons (confirm they look right to you).
2. Settings > General: pin another label and a nested one, unpin Community, move Notes above Messages: the sidebar follows at once; quit and relaunch: it is unchanged.
3. Select a label, then unpin it: the window returns to Inbox. Turn your changes back to the default afterwards.

## Notes (written during the build)
- Manual checks confirmed by Adam (2026-12-08): outline icons look right; pin, unpin and reorder update the sidebar live and persist.
- The picker first used a fixed-height `List` with `onMove`; it clipped and blocked the form's scrolling. Replaced with plain rows and up/down buttons (07e1eb0).
- The harness has no user labels (logged in FUTURE.md). The picker is untested UI.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
