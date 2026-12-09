# F03 Phase 06: Undo, banner and cleanup

- **Status:** TODO
- **Spec:** docs/features/F03-move-to-label/spec.md (v0.5)
- **Covers:** F03-AC9

## Objective
Make the move reversible per message and finish the user-facing and documentation loose ends.

## Prerequisites
- Phase 05 DONE (gates green).

## Scope
### In scope
- `MailRemovalReceipt` gains `kind: MailRemovalKind` (`archive`, `trash`, `move(to: String)`); `archiving` stays as a computed `kind == .archive` so existing call sites compile. Move receipts carry `priorLabels: [messageID: Set<String>]` limited to INBOX, UNREAD and the account's sort-label IDs, for every message modified.
- `restoreRemoval` (`GmailReaderStore.swift:312`), `MailRemovalUndo.actionName` and `confirmation` switch over the kind; `.move` never calls `untrash` or `setLabel("INBOX")`. The inverse groups messages with an identical prior set and sends one `modifyMessages` per group (add = the set, remove = (INBOX ∪ UNREAD ∪ sort IDs) − the set), then refreshes.
- `InboxModel.move` registers one undo per action and sets `removalNotice`; Undo name "Move"; banner "Conversation moved to Y" / "2 conversations moved to Y"; banner icon `folder.fill` in `MailUndoNotice.swift`.
- Docs: ARCHITECTURE gets a short "Move to label (F03)" section; PROGRESS and FUTURE leftovers.

### NOT in scope (do not implement)
- Any change to archive or trash semantics, or to Undo for them.

## Acceptance criteria
- [ ] **F03-AC9** GIVEN an accepted move of two threads, one with one unread and one read message WHEN Undo (⌘Z) THEN every modified message's INBOX, sort-label and UNREAD state is as before (the read message stays read) and the threads return to the original folder → `MoveToLabelTests/undoRestoresPerMessageState`
- [ ] **F03-AC9** (strings) GIVEN one thread and two threads moved to Y WHEN the banner shows THEN it reads "Conversation moved to Y" and "2 conversations moved to Y", and the Undo menu name is "Move" → `MoveToLabelTests/undoStrings`
- [ ] Existing archive and trash undo tests unchanged and green → `MailUndoOrderingTests`, `OptimisticRemovalTests`
- [ ] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Models/MailRemovalUndo.swift` — kind, receipt fields, strings (exists: yes)
- `Postie/Gmail/GmailReaderStore.swift` — `restoreRemoval` per kind (exists: yes)
- `Postie/Models/InboxModel.swift` — receipts and `registerRemovalUndo` for moves (exists: yes)
- `Postie/Views/MailUndoNotice.swift` — `.move` icon (exists: yes)
- `Postie/Localizable.xcstrings` — banner and Undo strings (exists: yes)
- `Tests/MoveToLabelTests.swift`, `Tests/MailUndoOrderingTests.swift`, `Tests/GmailMutationTests.swift` — receipt call sites and new tests (exists: yes)
- `docs/ARCHITECTURE.md`, `docs/FUTURE.md` — notes (exists: yes)

## Technical notes
- `MailRemovalReceipt(key:archiving:labels:)` is built in `Tests/MailUndoOrderingTests.swift:21,41,42` and `Tests/GmailMutationTests.swift:203`; keep those compiling through the `archiving` shim.
- `restoreRemoval` waits for an in-flight refresh and then refreshes (`GmailReaderStore.swift:312-325`); keep that ordering for moves.
- Undo restores only INBOX, sort labels and UNREAD on modified messages; it does not touch other labels.

## Manual checks
1. With the harness, move a thread with an unread message, press ⌘Z → the thread returns to the Inbox and is unread again; banner text matches.

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
