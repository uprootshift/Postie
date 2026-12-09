# Progress

## Now
- Feature: none
- Phase: none
- Branch: dev
- Next step: /feature-spec "<next idea>"
- Blockers: none

## Features

| ID | Feature | Status | Branch | PR |
|---|---|---|---|---|
| F01 | light-message-panels: force message list and message panels to light mode (setting, default off) | SHIPPED | feature/F01-light-message-panels | local only (no PR) |
| F02 | gmail-label-folders: Messages, Services, Community, Notes (pickable Gmail labels) as sidebar folders after Trash | SHIPPED | feature/F02-gmail-label-folders | |
| F03 | move-to-label: `v` popup moves selected threads to Inbox or Messages/Services/Community/Notes (depends on F02) | SHIPPED | feature/F03-move-to-label | local only (no PR) |
| F04 | account-colors: per-account color bar in the message list, color pill on the header's Account line, Color picker in Settings | SHIPPED | feature/F04-account-colors | local only (no PR) |

<!-- Feature statuses: IDEA → SPEC → APPROVED → PLANNED → BUILDING → SHIPPED → MERGED -->
<!-- Phase statuses: TODO → IN-PROGRESS → DONE | BLOCKED (reason) -->

<!--
Each feature gets a section like this once it is decomposed:

## F01 — ai-summary
Spec: docs/features/F01-ai-summary/spec.md

| Phase | Title | Status | Commits |
|---|---|---|---|
| 01 | summary-service | DONE | a1b2c3d..e4f5a6b |
| 02 | toolbar-action | IN-PROGRESS | |
-->

## F01 — light-message-panels
Spec: docs/features/F01-light-message-panels/spec.md

| Phase | Title | Status | Commits |
|---|---|---|---|
| 01 | light-panels-spike | DONE | 5263320..2747374 |
| 03 | body-and-overlays | DONE | (see log) |
| 04 | live-toggle-and-polish | DONE | 03e24ee..fed94cb |
| 05 | light-composer | DONE | 3ac01b3..ae3241d |

## F02 — gmail-label-folders
Spec: docs/features/F02-gmail-label-folders/spec.md

| Phase | Title | Status | Commits |
|---|---|---|---|
| 01 | mailbox-label-case | DONE | 463cbc4..a7a267e |
| 02 | label-api | DONE | e5f20d8..76d1159 |
| 03 | sync-membership | DONE | 064a327..fcfbd13 |
| 04 | sync-missing-labels | DONE | f2d5e83..86ca1bc |
| 05 | sidebar-label-folders | DONE | 492e75a..e7c397a |
| 06 | pin-logic-and-purge | DONE | e711b39..9c2a141 |
| 07 | settings-picker-and-polish | DONE | f9bd37d..07e1eb0 |

## F03 — move-to-label
Spec: docs/features/F03-move-to-label/spec.md

| Phase | Title | Status | Commits |
|---|---|---|---|
| 01 | move-rules-and-api | DONE | eb4ecb9..431fa3d |
| 02 | options-and-can-move | DONE | 96daa44..07f8aa1 |
| 03 | move-pipeline | DONE | 2c40a87..276a666 |
| 04 | popover-and-v-key | DONE | 19f9138..7dc11fc |
| 05 | multi-select-and-failures | DONE | 0716152..cfbc795 |
| 06 | undo-and-polish | DONE | d44fb91..702ac6f |

## F04 — account-colors
Spec: docs/features/F04-account-colors/spec.md

| Phase | Title | Status | Commits |
|---|---|---|---|
| 01 | color-model-and-store | DONE | efc6b20..29a6e86 |
| 02 | settings-circle-and-color-panel | DONE | 098aadc..e89601d |
| 03 | hub-color-and-header-pill | DONE | d68f1dd..8041fcd |
| 04 | list-bar | DONE | c9c7238..6247d11 |
| 05 | polish-and-checks | DONE | 9b79573 |

## Log
- 2026-12-09: F01 phase 03 (body-and-overlays) DONE; AC4 tests added (body already light, no production change); AC5 manual checks confirmed by Adam; verifier AC4 PASS. Phase 02 (light-toolbar) removed at Adam's request: toolbar stays dark, verified in phase 01.
- 2026-12-09: F01 phase 05 (light-composer) DONE; verifier PHASE COMPLETE; manual checks confirmed by Adam (header needed preferredColorScheme).
- 2026-12-09: F01 reopened: spec v0.4 adds AC9 (composer window light), phase 05 added. Adam asked for it.
- 2026-12-09: F01 phase 04 (live-toggle-and-polish) DONE; AC6 characterization test (mutation-checked), README line; verifier PHASE COMPLETE; AC6b/AC7 manual checks confirmed by Adam.
- 2026-12-09: F04 SHIPPED locally (no PR); verifier COMPLETE; merged to dev.
- 2026-12-09: F04 phase 05 (polish-and-checks) DONE, verifier PHASE COMPLETE; manual steps 1-6 confirmed by Adam; ARCHITECTURE.md updated. Next: /ship-feature F04.
- 2026-12-09: F04 phase 04 (list-bar) DONE, verifier PHASE COMPLETE; manual checks confirmed by Adam; white outline on selected row dropped (bar covers the highlight pill), bar widened to 8 pt and flush with the pane edge. Spec updated.
- 2026-12-09: F04 phase 03 (hub-color-and-header-pill) DONE, verifier PHASE COMPLETE; manual checks 1-3 confirmed by Adam.
- 2026-12-09: F04 phase 02 (settings-circle-and-color-panel) DONE, verifier PHASE COMPLETE; manual checks 1-4 confirmed by Adam.
- 2026-12-09: F04 phase 01 (color-model-and-store) DONE, verifier PHASE COMPLETE.
- 2026-12-09: F04 decomposed into 5 phases (plan(F04): phases).
- 2026-12-09: F04 spec v0.3 APPROVED by Adam.
- 2026-12-09: F04 critique round 2 (READY WITH CAVEATS) answered; spec v0.3.
- 2026-12-09: F04 critique round 1 (READY WITH CAVEATS) answered; spec v0.2.
- 2026-12-09: F04 spec v0.1 drafted.
- 2026-12-09: F03 SHIPPED (local fork only); verifier FEATURE COMPLETE; manual checks confirmed by Adam; merged to dev.
- 2026-12-09: F03 phase 06 DONE (move receipts, per-message Undo, banner; fixed undo target being freed after the banner); verifier PHASE COMPLETE; manual check confirmed by Adam. All phases done.
- 2026-12-09: F03 phase 04 DONE (Move to popover, `v` key); verifier PHASE COMPLETE; manual checks 1-7 confirmed by Adam. CLAUDE.md commands now carry SWIFT_ENABLE_BATCH_MODE=NO (Xcode 27.2 compiler bug).
<!-- Newest first. One line per event: date, feature/phase, what happened. -->
- 2026-12-09: F01 SHIPPED (local fork only); verifier found spec drift on AC8 (toolbar stays dark), spec fixed; manual checks confirmed earlier by Adam; merged to dev.
- 2026-12-09: F03 phase 05 DONE (multi-select batch move, failure rollback with selection restore); verifier PHASE COMPLETE; gate red only on the two known baselines.
- 2026-12-09: F03 phase 03 DONE (move pipeline: reader, hub, model); verifier PHASE COMPLETE; gate has env-only 513 failures.
- 2026-12-09: F03 phase 02 DONE (MoveToLabelOptions, canMove, hub moveOptions); verifier PHASE COMPLETE.
- 2026-12-09: F03 phase 01 DONE (move rules + modifyMessages); verifier PHASE COMPLETE.
- 2026-12-09: F03 decomposed into 6 phases (plan(F03): phases).
- 2026-12-09: F03 spec v0.5 APPROVED by Adam.
- 2026-12-09: F03 critique round 3 (READY WITH CAVEATS) answered; spec v0.5.
- 2026-12-09: F03 critique round 2 (NOT READY) answered; spec v0.4.
- 2026-12-09: F03 critique round 1 (NOT READY) answered; spec v0.2; rebased onto dev. Next: /critique-spec F03 round 2.
- 2026-12-08: F03 spec v0.1 drafted.
- 2026-12-09: Merged feature/F01-light-message-panels into dev (F01 phase 01 done; phases 02-04 still TODO). F02 was already in dev.
- 2026-12-08: F01 phase 01 done. Setting, light list and detail via NSAppearance aqua; sidebar and toolbar stay dark (toolbar decision reversed by Adam). Verifier PHASE COMPLETE; manual check passed after fixes.
- 2026-12-08: F02 shipped locally (no upstream PR). Feature gate green bar baseline failure; verifier PHASE COMPLETE; manual checks confirmed by Adam.
- 2026-12-08: F02 phase 07 done. Settings > General label folder picker (pin, unpin, move up/down via `hub.setPinnedLabels`), ARCHITECTURE updated, icons confirmed. Verifier PHASE COMPLETE.
- 2026-12-08: F02 phase 06 done. `PinnedLabels` pin/unpin/move; `MailHub.setPinnedLabels` (cancel, purge, Inbox fallback, write), `availableLabels` + `loadAvailableLabels()`; `GmailCacheSession.purge(mailbox:)`. Verifier PHASE COMPLETE.
- 2026-12-08: F02 phase 05 done. `PinnedLabels`, pinned label folders after Trash in sidebar and Mailbox menu (⌘8, ⌘9), label empty state. Verifier PHASE COMPLETE.
- 2026-12-08: F02 phase 04 done. Unresolved requested label re-snapshots empty so sync terminates; rebuild drops deleted label folders. Verifier PHASE COMPLETE.
- 2026-12-08: F02 decomposed into 7 phases (plan(F02): phases).
- 2026-12-08: F02 phase 01 done. `Mailbox.label(String)` with stable raw values, titles and icons; `Mailbox.system` replaces `allCases`. Verifier PHASE COMPLETE.
- 2026-12-08: F02 phase 02 done. `GmailAPI` resolves label names to IDs (`GmailLabelListing`), lists and searches by `labelIds`, reloads once on a stale label. Verifier PHASE COMPLETE.
- 2026-12-08: F02 phase 03 done. Sync carries the account label map; label folder membership and purge of vanished labels in `applySync`. Verifier PHASE COMPLETE.
- 2026-12-08 F01: critique waived (round 2 READY WITH CAVEATS), spec APPROVED v0.3, decomposed into 4 phases
