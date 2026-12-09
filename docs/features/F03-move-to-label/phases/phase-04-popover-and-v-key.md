# F03 Phase 04: The v key and the Move to popover

- **Status:** DONE
- **Spec:** docs/features/F03-move-to-label/spec.md (v0.5)
- **Covers:** F03-AC1b, F03-AC5b

## Objective
Put the data path behind the keyboard: `v` opens the popover, a letter or click moves the selected thread. After this phase the feature works for a single thread in the app.

## Prerequisites
- Phase 03 DONE (gates green).
- `MailHub` rows entry and `InboxModel.move` exist.

## Scope
### In scope
- `Views/MoveToLabelView.swift` (new): a `.popover` anchored to the list titled "Move to", rows with letters, first row highlighted, ↑/↓, Return, click, Escape; keys handled inside via `.onKeyPress`; focus returns to the list on close. A pure key-to-action mapping is unit-tested.
- `.onKeyPress` for `v` on the focused list in `ConversationListView`: captures the selected keys, asks the hub for rows, opens the popover only if rows exist and the selection and folder have not changed meanwhile; ignored while the search field has focus.
- `SelectionRegressionMail` conforms to `GmailLabelListing` returning the four sort labels, so the debug harness shows rows.
- Strings in `Localizable.xcstrings`: "Move to", row titles (reuse existing folder titles if present), banner strings are phase 06.

### NOT in scope (do not implement)
- Menu item, toolbar button, context-menu entries (non-goals); multi-select behaviour beyond what phase 03 already does; undo.

## Acceptance criteria
- [x] **F03-AC1b** GIVEN the popover model for rows Inbox, Messages, Services, Community, Notes WHEN opened THEN the first row is highlighted and ↑/↓ and Return choose rows → `MoveToLabelTests/keyHandling`
- [x] **F03-AC5b** GIVEN the popover is open WHEN Escape or an unlisted letter is pressed THEN Escape closes with no Gmail request and an unlisted letter is ignored with the popover still open → `MoveToLabelTests/escapeAndUnlistedLetters`
- [x] **F03-AC5b** (manual) `v` is ignored while the search field has focus and does not make the list jump to a row starting with "v" → manual checks below
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Views/MoveToLabelView.swift` — popover view and key mapping (exists: no (new))
- `Postie/Views/ConversationListView.swift` — `v` key handling and popover presentation; `listIsFocused` is owned by `GmailInboxView.swift:13` and passed in (exists: yes)
- `Postie/Models/SelectionRegressionMail.swift` — `GmailLabelListing` (exists: yes)
- `Postie/Localizable.xcstrings` — new strings (exists: yes)
- `Tests/MoveToLabelTests.swift` — key tests (exists: yes)
- `Tests/GmailSelectionRegressionTests.swift` — still passing with the new conformance (exists: yes)

## Technical notes
- Nearest patterns: `Views/ContactSuggestionsView.swift:36` for `.onKeyPress` (↑/↓/Return/Escape) and `Views/HTMLEditor.swift:139` for `.popover`.
- `List` type-select may swallow letters before `.onKeyPress`; the manual check below verifies it. If it does, record the workaround here.
- `v` must not fire from the search field, composer or detail pane (`searchIsFocused` in `GmailInboxView`).

## Manual checks
Run with `-PostieSelectionRegression`, all four labels pinned (the default):
1. Select a thread in Inbox, list focused. Press `v` → popover "Move to" with Messages, Services, Community, Notes (no Inbox row), first row highlighted; selection does not jump to a row starting with "v".
2. Press `x` → popover stays.
3. Press Escape → closes, thread still selected.
4. Click the search field, type `v` → `v` is typed, no popover.
5. Select a thread in Trash, press `v` → nothing.
6. Choose Messages → the thread leaves the Inbox list and selection moves to the next row.
7. Run `GmailSelectionRegressionTests` → passes.

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->
- 2026-12-09: before any AC was committed, `xcodebuild test` fails to compile the PostieTests target on clean HEAD (verified with `git stash -u`, and after `xcodebuild clean`): `Tests/GmailTestSupport.swift:41` "'nonisolated' modifier cannot be applied to this declaration" (`actor FixtureTransport`) and `:46` "'nonisolated' on an actor's synchronous initializer is invalid". Xcode is 27.2 (27B52). The file is outside this phase's list, so not touched.
- 2026-12-09 diagnosis: the error is a Swift 6 batch-mode compiler bug, not a source problem. It comes and goes with how the compiler groups Tests files into batches (it passed once, after unrelated edits). `SWIFT_ENABLE_BATCH_MODE=NO` on the xcodebuild command line builds and passes every time. Tried and ruled out: moving `strippingBodyData` into the actor, `nonisolated` on `Mode`, `nonisolated` on the static func, `xcodebuild clean`, wiping DerivedData (then re-resolved packages).
- With that flag, `MoveToLabelTests/keyHandling` and `escapeAndUnlistedLetters` pass against the real `MoveToLabelKeys` (RED was confirmed first: both failed against the stub).
- Resolved: option chosen by the user, `SWIFT_ENABLE_BATCH_MODE=NO` added to every command in CLAUDE.md.
- (Earlier note) Uncommitted work in tree: `Postie/Views/MoveToLabelView.swift` (stub `MoveToLabelKeys`, `handle` returns `.ignored`) and the two AC1b/AC5b tests appended to `Tests/MoveToLabelTests.swift`. They have not been run, so RED is unconfirmed.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.


- Manual checks 1-6 confirmed by Adam on 2026-12-09: popover opens on `v`, letter and click both move the thread. Check 7 (`GmailSelectionRegressionTests`) run by Claude: passes. No type-select workaround was needed.
- For later phases: `ConversationListView` takes `searchIsFocused` and owns the popover state; choosing a row calls `model.move(keys, to: row.title)`.
