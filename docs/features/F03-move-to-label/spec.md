# F03: Move to label shortcut (v)

- **Status:** DRAFT
- **Version:** v0.3
- **Owner:** Adam Morris
- **Branch:** feature/F03-move-to-label (from `dev`, which includes F02)
- **Related:** fork-only (no upstream PR). Builds on F02 (`PinnedLabels`, `GmailLabelListing`). Lifts F02's non-goal "applying or removing labels", for the four sort labels and Inbox only. Critique: `critique.md` (round 1).

## 1. Problem and outcome
- **User story:** As a Postie user who files mail into Messages, Services, Community and Notes, I want to press `v` on selected conversations and pick a destination from a small popup so that I can sort mail from the keyboard.
- **Why now:** F02 shows those labels as folders, but mail can only be filed in Gmail itself.
- **Success looks like:** Select a thread, press `v` then a letter (`i`, `m`, `s`, `c`, `n`); the thread is filed there, marked read, and Undo (⌘Z) puts it back.

Terms: the "sort labels" are Messages, Services, Community, Notes (fixed; `PinnedLabels.defaultNames`, `Postie/Models/PinnedLabels.swift:6`, as a separate constant that does not follow the pin list). A "move" sets membership among INBOX and the sort labels to exactly the chosen one. "Received messages" are a thread's messages not labelled SENT.

## 2. Scope
### In scope
- `v` with the list pane focused and one or more movable threads selected opens a popup titled "Move to" over the list. Rows: Inbox (`i`), Messages (`m`), Services (`s`), Community (`c`), Notes (`n`), each showing its letter. Inbox is highlighted first; ↑/↓ move the highlight, Return chooses it, a click or the letter chooses directly, Escape closes with no change.
- Rows shown: Inbox always, except it is hidden when the open folder is Inbox. A sort label is shown only if it is pinned in Settings (F02), every selected thread's account has it, and it is not the open folder. A label whose account list cannot be loaded counts as not available (Inbox only is shown).
- Move to a sort label: add it, remove INBOX and the other sort labels. Move to Inbox: add INBOX, remove all four sort labels, pinned or not. Other labels (Starred, Receipts, ...) are untouched. Only label IDs the account has are sent.
- The change applies to received messages only. Messages the user sent keep their labels, so they stay in Sent.
- The move also marks the thread read: UNREAD is removed from every received message in it.
- Works in Inbox, Sent, Archive, label folders and on search results. Not in Outbox, Drafts, Trash or Junk, nor on search results carrying TRASH or SPAM (Gmail keeps those hidden from the target folder).
- Multi-selection, each thread in its own account. If some selected threads cannot be moved (Trash, Junk, Outbox, Drafts, or a search result tagged TRASH or SPAM), `v` still works: the popup applies to the movable ones and the others are left exactly as they are. `v` does nothing only when none can be moved. One Undo per action, with the normal undo banner and Edit > Undo (`removalNotice`).
- After a move, a thread that no longer belongs in the open folder leaves the list at once (optimistic, rolled back on failure). One that still belongs (Sent, Archive, search results) stays, with its labels updated in place.

### Non-goals (explicitly NOT doing)
- Configurable options, letters or shortcut; more than these four labels; creating labels.
- A menu item, toolbar button, `BulkConversationContextMenu` or `ConversationContextMenu` entry.
- Moving to Archive, Junk or Trash, or adding a label while keeping Inbox.
- `v` from the search field, composer or detail pane; any other change to list key handling.
- Changes to F02 pinning, sidebar or sync rules; unread counts or Dock badge.

## 3. Acceptance criteria

**F03-AC1: Open the popup**
- GIVEN the list is focused with a movable thread selected in Sent and all four labels pinned and present
- WHEN the user presses `v`
- THEN a popup "Move to" lists Inbox, Messages, Services, Community, Notes with their letters, Inbox highlighted

**F03-AC2: Move to a sort label**
- GIVEN a thread in Inbox with an unread received message, and a sent message of the user's
- WHEN the user presses `s`
- THEN for the received messages Gmail receives add Services, remove INBOX, Messages, Community, Notes and UNREAD; the sent message is not modified; the popup closes and the thread leaves the Inbox list

**F03-AC3: Move to Inbox**
- GIVEN a thread labelled Notes and Messages, selected in Notes
- WHEN the user presses `v` then `i`
- THEN its received messages get add INBOX, remove all four sort labels; the thread leaves the Notes list; Notes is not offered in that popup

**F03-AC4: Unavailable labels and own folder omitted (edge case)**
- GIVEN Community is unpinned, one selected thread's account has no Notes label, and the open folder is Messages
- WHEN the user presses `v`
- THEN the popup lists Inbox and Services only; `c`, `n` and `m` do nothing

**F03-AC5: Cancel and non-applicable states**
- GIVEN the popup is open
- WHEN the user presses Escape, or a letter not listed
- THEN Escape closes it with no Gmail request and the selection unchanged; an unlisted letter is ignored and the popup stays open
- AND `v` does nothing when no selected thread can be moved (no selection, Outbox, Drafts, Trash, Junk, search results with TRASH or SPAM), or while the search field has focus

**F03-AC6: Thread stays in its folder**
- GIVEN a thread selected in Sent (or Archive, or a search result)
- WHEN the user moves it to Notes
- THEN it stays in the list with its labels updated and is marked read; outside search it leaves only if it no longer belongs to that folder

**F03-AC7: Multi-select across accounts, some unmovable**
- GIVEN three threads from two accounts are selected, plus a search-result thread tagged TRASH
- WHEN the user moves them to Messages
- THEN each movable thread is modified in its own account using that account's label IDs, the TRASH one is not modified and stays selected and listed, and one Undo covers only the moved threads

**F03-AC8: Failure rolls back (edge case)**
- GIVEN Gmail rejects the change for one thread
- WHEN the user moves it
- THEN it reappears with its selection restored, the error is shown as other mutation errors are, and no Undo is registered for it

**F03-AC9: Undo**
- GIVEN an accepted move of two threads, one with an unread message
- WHEN the user presses ⌘Z (Undo name "Move"; banner "Conversation moved to Notes" / "2 conversations moved to Notes")
- THEN each received message's INBOX, sort-label and UNREAD state returns to what it was and the threads return to the original folder

## 4. Approach (fit with the existing code)
- **Design:** follow the archive/trash pipeline: `InboxModel.remove(_ keys:archiving:)` (`Models/InboxModel.swift:290`) → `MailHub.remove` → `GmailReaderStore.mutate` → `MailRemovalUndo`. New `InboxModel.move(keys, to:)`, `MailHub.move`, `MailHub.canMove(_:)` (modelled on `canTrash`, `Gmail/MailHub.swift:669`, with the folder and TRASH/SPAM rules above). `GmailReaderStore` gets `labelIDs() async -> [String: String]?` (cast `api as? any GmailLabelListing`, like `userLabelNames()`), resolved per selected account on `v` before the popup opens. The popup is a new `Views/MoveToLabelView.swift`, opened from a `.onKeyPress` on the focused list in `Views/ConversationListView.swift` (`listIsFocused` exists there).
- **Mutation:** the protocol method is ID-based, `GmailMutating.modifyMessages(ids:add:remove:)`, one `messages/batchModify` call per account (new; confirm the endpoint in the first phase), because the `/threads/{id}/modify` used by `setLabel` and `archive` (`Gmail/GmailAPI.swift:349`) cannot skip sent messages. Names resolve to IDs in the reader. Stay-or-leave uses `belongs(to:labelMap:)` (`Gmail/GmailSync.swift`) on the post-move labels; staying rows update in place as `GmailReaderStore.setLabel` does.
- **Undo:** `MailRemovalReceipt.archiving: Bool` becomes `enum MailRemovalKind { archive, trash, move(to: String) }` in `Models/MailRemovalUndo.swift`, with each received message's prior labels. A move's inverse is one `modifyMessages` that restores INBOX, sort labels and UNREAD only; it never untrashes. Banner and Undo strings as in AC9.
- **Impacted code:** `Gmail/GmailAPI.swift`, `Gmail/GmailReaderStore.swift`, `Gmail/MailHub.swift`, `Models/InboxModel.swift`, `Models/MailRemovalUndo.swift`, `Models/PinnedLabels.swift`, `Models/SelectionRegressionMail.swift` (a `GmailMutating` conformer), `Views/ConversationListView.swift`, `Views/MoveToLabelView.swift` (new), `Localizable.xcstrings` ("Move to", the row titles, the banner), tests `Tests/MoveToLabelTests.swift` (new), `Tests/GmailMutationTests.swift`, `Tests/ControlledRemovalAPI.swift` (extended with an injected per-account label map and recorded calls), `Tests/MailHubTests.swift`, `Tests/InboxAutoReadTests.swift`.
- **Data / contracts:** no schema change; cached membership follows the optimistic update and the next sync.
- **Dependencies:** F02 (merged to `dev`); no new libraries.
- **Alternatives considered:** a menu command with `v` as key equivalent (a bare letter would fire while typing); thread-level `/modify` (would also relabel sent messages).

## 5. Norms and safeguards
- **Conventions:** copy the nearest pattern (CLAUDE.md); `String(localized:)`; no logging of mail content, addresses or tokens.
- **Security / privacy:** existing `gmail.modify` scope; nothing stored.
- **Upstream fit:** fork-only.

## 6. Verification matrix

| AC | Verification | Test / check | Runs in |
|---|---|---|---|
| F03-AC1 | Unit test + manual | `MoveToLabelTests/optionsListed`; manual steps below | phase gate, ship |
| F03-AC2 | Unit test | `MoveToLabelTests/moveToSortLabel` (sent message untouched, UNREAD removed) | phase gate |
| F03-AC3 | Unit test | `MoveToLabelTests/moveToInbox` | phase gate |
| F03-AC4 | Unit test | `MoveToLabelTests/unavailableAndOwnFolderOmitted` | phase gate |
| F03-AC5 | Unit test + manual | `MoveToLabelTests/canMoveRules`; manual steps below | phase gate, ship |
| F03-AC6 | Unit test | `MoveToLabelTests/staysInFolderAndSearch` | phase gate |
| F03-AC7 | Unit test | `MoveToLabelTests/multiAccount` | phase gate |
| F03-AC8 | Unit test | `MoveToLabelTests/failureRollsBack` | phase gate |
| F03-AC9 | Unit test | `MoveToLabelTests/undoRestoresState` | phase gate |

Manual steps (debug harness `-PostieSelectionRegression`): 1. Select a thread in Inbox, list focused. 2. Press `v`: popup "Move to" with rows Messages, Services, Community, Notes (no Inbox row), selection does not jump to a row starting with "v". 3. Press `x`: popup stays. 4. Press Escape: closes, thread still selected. 5. Click the search field, type `v`: `v` is typed, no popup. 6. Select a thread in Trash, press `v`: nothing.

## 7. Open questions
- [ ] In search results the own-folder rule uses the folder being searched; with no single folder, all rows show. (best guess)
- [ ] `messages/batchModify` replaces `threads/modify`; confirm the endpoint and its 1000-id limit in phase 1.
- [ ] `MailActions` (archive/trash) disable for a mixed selection, but `v` filters instead; the popup's label list uses only the movable threads' accounts. (best guess)

## 8. Decision log
- 2026-12-09 v0.3: Adam confirmed: move changes received messages only; Undo restores UNREAD; a mixed selection moves the movable threads and leaves the rest untouched.
- 2026-12-08 v0.1: initial draft. Adam: exclusive move; Inbox drops the four labels; options only when pinned; multi-select, Undo and search results in scope.
- 2026-12-09 v0.2: after critique round 1. Adam: move touches received messages only, not sent; own-folder option hidden; moves do not remove a thread from search results; Inbox drops all four labels, pinned or not; moving marks the thread read. Added: Trash/Junk excluded, `canMove`, per-account label resolution, ID-based mutation, `MailRemovalKind`, strings, popup keys, manual steps. Rebased onto `dev` (F02 shipped); branch question closed.
