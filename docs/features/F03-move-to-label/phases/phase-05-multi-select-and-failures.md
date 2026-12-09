# F03 Phase 05: Several threads, mixed selections and failures

- **Status:** TODO
- **Spec:** docs/features/F03-move-to-label/spec.md (v0.5)
- **Covers:** F03-AC7, F03-AC8

## Objective
Make `v` correct for realistic selections (several threads, two accounts, some unmovable) and for Gmail rejecting a change.

## Prerequisites
- Phase 04 DONE (gates green).

## Scope
### In scope
- `InboxModel.move` over a multi-selection: each movable thread is modified in its own account with that account's label IDs; unmovable threads (for example a search result tagged TRASH) are left untouched and stay listed; selection follows the next-row rule when a moved thread leaves, and is unchanged when none leaves.
- Failure: a rejected change reappears the thread with its selection restored, the error shows as other mutation errors do (`mailboxError`), and no undo is registered. If a thread's first call succeeds and a later call fails, the same applies and the first call is not reverted; the next sync shows Gmail's state.
- Batch captures its targets before starting, like `InboxModel.remove(_ keys:archiving:)` (`InboxModel.swift:290`).

### NOT in scope (do not implement)
- Undo receipts and banner (phase 06).

## Acceptance criteria
- [ ] **F03-AC7** GIVEN three threads from two accounts selected plus a search-result thread tagged TRASH WHEN moved to a sort label THEN each movable thread is modified in its own account with that account's label IDs, the TRASH thread is not modified and stays listed, the moved threads stay listed with updated labels, and the selection is unchanged → `MoveToLabelTests/multiAccountSomeUnmovable`
- [ ] **F03-AC7** (folder) GIVEN several threads selected in the Inbox WHEN moved THEN they leave and selection follows the next-row rule → `MoveToLabelTests/multiSelectLeavesFolder`
- [ ] **F03-AC8** GIVEN Gmail rejects the change for one thread WHEN moved THEN it reappears with its selection restored, the error is shown, and no undo notice exists → `MoveToLabelTests/failureRollsBack`
- [ ] **F03-AC8** (second call) GIVEN the first call succeeds and the second is rejected WHEN moved THEN the same applies and the first call is not reverted → `MoveToLabelTests/secondCallFailureIsLeftForSync`
- [ ] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Models/InboxModel.swift` — batch `move`, rollback and selection restore (exists: yes)
- `Postie/Gmail/MailHub.swift`, `Postie/Gmail/GmailReaderStore.swift` — failure handling in `move` (exists: yes)
- `Tests/MoveToLabelTests.swift`, `Tests/ControlledRemovalAPI.swift` — reject a chosen call (exists: yes)
- `Tests/MailHubTests.swift` — two-account fixtures (exists: yes)

## Technical notes
- Copy the rollback test shape from `OptimisticRemovalTests` (`Archive and Trash disappear before Gmail responds and return on failure`) and `MailUndoOrderingTests` for the held-response fake.
- `MailActions` (archive and trash) disable for a mixed selection but `v` filters instead (spec §7).

## Manual checks
1. None; covered by the harness checks in phase 04.

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
