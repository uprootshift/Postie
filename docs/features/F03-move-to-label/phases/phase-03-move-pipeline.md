# F03 Phase 03: Move one thread end to end (no UI)

- **Status:** TODO
- **Spec:** docs/features/F03-move-to-label/spec.md (v0.5)
- **Covers:** F03-AC2b, F03-AC3b, F03-AC6c, F03-AC6b

## Objective
Make a move actually happen through the existing per-thread pipeline: optimistic leave or stay, per-message Gmail calls, marked read, selection rule. This is the walking skeleton for the data path.

## Prerequisites
- Phase 02 DONE (gates green).
- `GmailConversation.moved(...)`, `modifyMessages`, `canMove` and the rows entry exist.

## Scope
### In scope
- `GmailReaderStore.move(...)`: resolves target and sort IDs, builds the per-message change lists from `moved(...)`, calls `modifyMessages` (up to two calls outside Sent: received then sent; one in Sent), then either drops the row (when `belongs(to:labelMap:)` on the post-move labels says it left) or updates labels in place (reader rows, `selectedConversation`, `bodies`). The stay-or-leave decision is made before the network call.
- `MailHub.move(_ key:, to:)` and `MailHub.updateSearchResult` use, shaped like `remove(_:archiving:)` (`pendingRemovals`, search handling); in search results the thread always stays, with labels updated.
- `InboxModel.move(_ keys: Set<ConversationKey>, to:)` for one or more keys: if a moved thread leaves the list, selection follows the usual next-row rule (`selection.finishRemoval`); if none leaves, the selection is unchanged.
- Marking read happens through the same call (UNREAD removed from received messages); no separate request.

### NOT in scope (do not implement)
- Popover and `v` key (phase 04); multi-account and mixed-selection coverage, failure rollback tests (phase 05); undo receipts and banner (phase 06).

## Acceptance criteria
- [ ] **F03-AC2b** GIVEN a thread in the Inbox list with an unread received message WHEN moved to sort label Y THEN the call carries add Y and remove INBOX, other sort labels, UNREAD, the thread leaves the Inbox list and selection moves to the next row → `MoveToLabelTests/moveToSortLabelLeavesInbox`
- [ ] **F03-AC3b** GIVEN a thread selected in a label folder carrying several sort labels, with a sent reply, no draft carrying one WHEN moved to Inbox THEN the thread leaves that folder → `MoveToLabelTests/moveToInboxLeavesLabelFolder`
- [ ] **F03-AC6c** GIVEN a thread in Sent with sent messages and a received message in the Inbox WHEN moved THEN only the sent messages are sent to Gmail, the thread stays in Sent, and the received message is not modified or marked read → `MoveToLabelTests/moveFromSentStaysInSent`
- [ ] **F03-AC6b** GIVEN a thread in Archive or in search results WHEN moved to a sort label THEN it stays in the list with updated labels, marked read, and the selection is unchanged → `MoveToLabelTests/staysInFolderAndSearch`
- [ ] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Gmail/GmailReaderStore.swift` — `move`, in-place update, stay-or-leave (exists: yes)
- `Postie/Gmail/MailHub.swift` — `move`, search-result update (exists: yes)
- `Postie/Models/InboxModel.swift` — `move(_:to:)` (exists: yes)
- `Postie/Models/SelectionRegressionMail.swift` — keep its per-message `modifyMessages` consistent with a refresh (exists: yes)
- `Tests/MoveToLabelTests.swift`, `Tests/ControlledRemovalAPI.swift` — recorded `modifyMessages` calls and an injected label map (exists: yes)

## Technical notes
- Copy `GmailReaderStore.mutate` (`GmailReaderStore.swift:439`) for the generation guards, `refresh()` and `mailboxMutationGeneration`; copy `setLabel` (`:418`) for the in-place update; copy `InboxModel.remove` (`InboxModel.swift:246`) for `selection.beginRemoval`/`finishRemoval`.
- Only IDs the account has are sent (skip sort labels missing from the account's map).
- Messages that arrived after the list loaded are not moved (spec §2); do not re-fetch.
- Existing tests to keep green: `OptimisticRemovalTests`, `InboxAutoReadTests`, `GmailMutationTests`.

## Manual checks
1. None (no UI yet).

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
