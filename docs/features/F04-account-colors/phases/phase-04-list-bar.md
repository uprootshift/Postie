# F04 Phase 04: Account bar on message list rows

- **Status:** TODO
- **Spec:** docs/features/F04-account-colors/spec.md (v0.3)
- **Covers:** F04-AC3

## Objective
Draw the account color bar on every list row with 2+ accounts, visible on the selected row, without disturbing row-height measurement.

## Prerequisites
- Phase 03 DONE (gates green).
- `MailHub.color(for:)` exists.

## Scope
### In scope
- `MailThreadRow` gets `accountColor: Color?` (like `accountEmail`). When non-nil: leading padding of bar width + 4 pt and a bar (about 4 pt wide, full padded row height) as `.background(alignment: .leading)`, both inserted between `.padding(.vertical, 6)` and `.fixedSize` (`MailComponents.swift:95-98`). On `prominence == .increased` the bar gets a 1 pt white outline. nil: layout unchanged.
- `ConversationListView.swift:62-64` passes `hub.color(for: item.key.accountID)`.

### NOT in scope (do not implement)
- Sidebar, other surfaces, whole-row tint (spec non-goals).

## Acceptance criteria
- [ ] **F04-AC3** GIVEN one account WHEN rows are shown THEN `accountColor` is nil, no bar, and row layout is unchanged → `ConversationListLayoutTests` (existing suite still passes; add `MailThreadRowTests/noBarWithoutColor` only if a pure hook exists)
- [ ] **F04-AC3** GIVEN 2+ accounts, rows read, unread and selected WHEN shown THEN each row has a bar in its own account's color, the selected one outlined in white → manual checks below
- [ ] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Views/MailComponents.swift` — `MailThreadRow` bar and padding (exists: yes)
- `Postie/Views/ConversationListView.swift` — pass the color (exists: yes)
- `Postie/Views/MailThreadRowPreviews.swift` — preview with a color (exists: yes)
- `Tests/ConversationListLayoutTests.swift` — only if a case is needed (exists: yes)

## Technical notes
- Known baseline failure: `ConversationListLayoutTests/insertedNotification`; compare against it, do not fix it.
- Row sizing is fragile (`NativeListRowSizing`, `.fixedSize`): padding and background before `.fixedSize`, never an `HStack` sibling with `maxHeight: .infinity`.
- Bar width constant 4 pt (spec open question); keep it one named constant.

## Manual checks
1. 2+ accounts, Inbox: bar on every row (read and unread), text shifted equally.
2. Select a row: bar still visible with a white outline, including for the blue account.
3. With one account connected (or the harness `-PostieSelectionRegression`): no bar, rows look as before.
4. Run `ConversationListLayoutTests`: only the known baseline failure.

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
