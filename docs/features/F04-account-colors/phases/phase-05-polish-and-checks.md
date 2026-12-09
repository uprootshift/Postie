# F04 Phase 05: Whole-feature checks and polish

- **Status:** DONE
- **Spec:** docs/features/F04-account-colors/spec.md (v0.3)
- **Covers:** F04-AC2 (live propagation), F04-AC4 (all folders)

## Objective
Verify the colors flow end to end, tidy strings and docs, and clear anything left in Notes.

## Prerequisites
- Phases 01 to 04 DONE (gates green).

## Scope
### In scope
- Walk the spec's manual steps 1 to 6 with 2+ real accounts; fix defects found (small fixes only).
- Update `docs/ARCHITECTURE.md` (account colors, `AccountColorPanel`); confirm `Localizable.xcstrings` has no missing or stale strings; resolve the bar-width and palette open questions with Adam.

### NOT in scope (do not implement)
- New behaviour beyond the spec.

## Acceptance criteria
- [x] **F04-AC2** GIVEN the Settings panel open WHEN a color is dragged THEN the list bars, header pill and Settings circle update together without jitter, with 200+ rows visible the list stays responsive → manual checks below
- [x] **F04-AC4** pill shown in Inbox, Drafts and Outbox → manual checks below
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `docs/ARCHITECTURE.md` — short entry (exists: yes)
- `Postie/Localizable.xcstrings` — review (exists: yes)
- any file needing a small fix from the manual run

## Technical notes
- Keep this phase small; anything bigger goes to `docs/FUTURE.md`.

## Manual checks
Spec §6 manual steps 1 to 6, in the real app with 2+ accounts, including 3b (closing Settings closes the panel) and the 200+ row drag.

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->
- Manual steps 1-6 (incl. 2b, 3b, 200+ row drag) confirmed passing by Adam, 2026-12-09.
- Bar width: 8 pt, flush with pane edge, set in phase 04 after Adam saw it. Palette hex values: Adam did not ask for changes (not explicitly answered).
- Strings: only "Color…" is new; catalog is complete.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
