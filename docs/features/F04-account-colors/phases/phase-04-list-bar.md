# F04 Phase 04: Account bar on message list rows

- **Status:** DONE
- **Spec:** docs/features/F04-account-colors/spec.md (v0.3)
- **Covers:** F04-AC3

## Objective
Draw the account color bar on every list row with 2+ accounts, visible on the selected row, without disturbing row-height measurement.

## Prerequisites
- Phase 03 DONE (gates green).
- `MailHub.color(for:)` exists.

## Scope
### In scope
- `MailThreadRow` gets `accountColor: Color?` (like `accountEmail`). When non-nil: leading padding of bar width + 4 pt and a bar (8 pt wide, flush with the pane edge via a 0 leading list row inset, full padded row height) as `.background(alignment: .leading)`, both inserted between `.padding(.vertical, 6)` and `.fixedSize` (`MailComponents.swift:95-98`). nil: layout unchanged.
- `ConversationListView.swift:62-64` passes `hub.color(for: item.key.accountID)`.

### NOT in scope (do not implement)
- Sidebar, other surfaces, whole-row tint (spec non-goals).

## Acceptance criteria
- [x] **F04-AC3** GIVEN one account WHEN rows are shown THEN `accountColor` is nil, no bar, and row layout is unchanged → `ConversationListLayoutTests` (existing suite still passes; add `MailThreadRowTests/noBarWithoutColor` only if a pure hook exists)
- [x] **F04-AC3** GIVEN 2+ accounts, rows read, unread and selected WHEN shown THEN each row has a bar in its own account's color, including the selected one → manual checks below
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Views/MailComponents.swift` — `MailThreadRow` bar and padding (exists: yes)
- `Postie/Views/ConversationListView.swift` — pass the color (exists: yes)
- `Postie/Views/MailThreadRowPreviews.swift` — preview with a color (exists: yes)
- `Tests/ConversationListLayoutTests.swift` — only if a case is needed (exists: yes)

## Technical notes
- Known baseline failure: `ConversationListLayoutTests/insertedNotification`; compare against it, do not fix it.
- Row sizing is fragile (`NativeListRowSizing`, `.fixedSize`): padding and background before `.fixedSize`, never an `HStack` sibling with `maxHeight: .infinity`.
- Bar width constant 8 pt (changed from 4 after review); keep it one named constant.

## Manual checks
1. 2+ accounts, Inbox: bar on every row (read and unread), text shifted equally.
2. Select a row: bar still visible, including for the blue account. (White outline dropped by Adam, 2026-12-09: the bar covers the highlight pill.)
3. With one account connected (or the harness `-PostieSelectionRegression`): no bar, rows look as before.
4. Run `ConversationListLayoutTests`: only the known baseline failure.

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->
- Manual checks 1, 3, 4 confirmed by Adam. Check 2: the white outline did not show because the bar covers the highlight pill exactly; Adam dropped the outline requirement and asked for an 8 pt bar against the pane's leading edge (row inset 0 when a color is present; `MailThreadRow.listLeadingInset` = 8 keeps text position).
- No new automated test: no pure hook exists; the nil case is covered by phase 03's `MailHub.color(for:)` test.
- A CodeSign failure on a stale `Postie.app` in DerivedData was fixed by deleting that built app.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
