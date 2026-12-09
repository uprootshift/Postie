# F03: Move to label shortcut (v)

- **Status:** SHIPPED
- **Version:** v0.5
- **Owner:** Adam Morris
- **Branch:** feature/F03-move-to-label (from `dev`, which includes F02)
- **Related:** fork-only (no upstream PR). Builds on F02 (`PinnedLabels`, `GmailLabelListing`). Lifts F02's non-goal "applying or removing labels", for the sort labels and Inbox only. Critique: `critique.md` (rounds 1 to 3).

## 1. Problem and outcome
- **User story:** As a Postie user who files mail into a few Gmail labels, I want to press `v` on selected conversations and pick a destination from a small popup so that I can sort mail from the keyboard.
- **Why now:** F02 shows those labels as folders, but mail can only be filed in Gmail itself.
- **Success looks like:** Select a thread, press `v` then a letter; the thread is filed there, marked read, and Undo (⌘Z) puts it back.

Terms:
- **Sort labels:** the fixed set Messages, Services, Community, Notes (`PinnedLabels.defaultNames`, `Postie/Models/PinnedLabels.swift:6`, kept as its own constant so it does not follow the pin list). Every rule below holds for any of them; the examples name one only for readability.
- **Received message:** a message in the thread with neither SENT nor DRAFT. **Sent message:** one with SENT and not DRAFT. SENT and DRAFT are never added or removed, so sent mail stays in Sent.
- **Move (any folder except Sent):** the target label is added to received messages; INBOX and every other sort label are removed from every non-draft message, sent ones included, so the thread leaves its old folder. Drafts are never modified.
- **Move from Sent (special case):** only the user's sent messages change (target added; INBOX and the other sort labels removed). The rest of the thread, in other folders, is left exactly as it is, and nothing is marked read. This applies when the open folder is Sent, including a search limited to it (`searchScope == .folder`).

## 2. Scope
### In scope
- `v` with the list pane focused and at least one movable thread selected opens a `.popover` anchored to the list, titled "Move to". Rows: Inbox (`i`), Messages (`m`), Services (`s`), Community (`c`), Notes (`n`), each showing its letter. The first row is highlighted; ↑/↓ move the highlight, Return chooses it, a click or the letter chooses directly, Escape closes with no change. Keys are handled inside the popover; focus returns to the list on close.
- Rows shown: Inbox, unless the open folder is Inbox (in a search, the own-folder rule applies only when `searchScope == .folder`; with `.allMail` every row shows); a sort label only if it is pinned in Settings (F02), every movable selected thread's account has it, and it is not the open folder. If an account's labels cannot be loaded, its sort labels count as unavailable. If no row qualifies, `v` does nothing. Selected keys are captured when `v` is pressed; if the selection or folder changes before the labels arrive, no popover opens.
- Move to a sort label: add it, remove INBOX and the other three. Move to Inbox: add INBOX, remove all four sort labels, pinned or not, that the account has. Other labels (Starred, Receipts, ...) are untouched. Only label IDs the account has are sent.
- A move outside Sent marks the thread read: UNREAD is removed from every received message.
- Works in Inbox, Sent, Archive, label folders and on search results. Not in Outbox, Drafts, Trash or Junk, nor on search results carrying TRASH or SPAM, nor on local drafts, nor on a thread with nothing to change (outside Sent, no received message; in Sent, no sent message).
- Multi-selection, each thread in its own account. Threads that cannot be moved are left exactly as they are while the movable ones move; `v` does nothing only when none can be moved. One Undo per action, with the normal undo banner and Edit > Undo (`removalNotice`).
- A thread that no longer belongs in the open folder leaves the list at once (optimistic, rolled back on failure), and selection advances by the usual next-row rule so the user can keep moving down. One that still belongs (Sent, Archive, and every search result) stays, with its labels updated in place. If no moved thread leaves the list, the selection is unchanged.
- Messages that arrive after the list loaded are not moved; the thread reappears after the next sync and can be moved again. A draft carrying the open folder's label keeps the thread there, since drafts are never modified.

### Non-goals (explicitly NOT doing)
- Configurable options, letters or shortcut; more than these four labels; creating labels.
- A menu item, toolbar button, `BulkConversationContextMenu` or `ConversationContextMenu` entry.
- Moving to Archive, Junk or Trash, or adding a label while keeping Inbox.
- `v` from the search field, composer or detail pane; any other change to list key handling.
- Deleting only the sent messages of a thread from Sent (today trash takes the whole thread); recorded in `docs/FUTURE.md`.
- Changes to F02 pinning, sidebar or sync rules; no change to how unread counts or the Dock badge are computed (they follow the existing `refresh()`).

## 3. Acceptance criteria
In the ACs, "X" is any sort label and "Y" any other.

**F03-AC1: Open the popup**
- GIVEN the list is focused with a movable thread selected in Sent and all four sort labels pinned and present
- WHEN the user presses `v`
- THEN a popup "Move to" lists Inbox, Messages, Services, Community, Notes with their letters, Inbox highlighted

**F03-AC2: Move to a sort label**
- GIVEN a thread in Inbox with a read and an unread received message, a sent reply of the user's carrying SENT and X, and a draft
- WHEN the user chooses Y
- THEN the received messages get add Y, remove INBOX, the other three sort labels and UNREAD; the sent reply loses INBOX and every sort label but keeps SENT; the draft is not modified; the thread leaves the Inbox list and selection moves to the next row

**F03-AC3: Move to Inbox removes every sort label**
- GIVEN a thread selected in a label folder, carrying any combination of the four sort labels (for example all four), with a sent reply that also carries some of them and no draft carrying a sort label
- WHEN the user presses `v` then `i`
- THEN received messages get add INBOX and lose all four sort labels, the sent reply loses all four and keeps SENT, the thread leaves the open folder, and the open folder's own label is not offered

**F03-AC4: Unavailable labels and own folder omitted (edge case)**
- GIVEN one sort label is unpinned, another is missing from one selected thread's account, and the open folder is a third sort label
- WHEN the user presses `v`
- THEN the popup lists Inbox and the remaining available label only; the letters of the omitted ones do nothing

**F03-AC5: Cancel and non-applicable states**
- GIVEN the popup is open
- WHEN the user presses Escape, or a letter not listed
- THEN Escape closes it with no Gmail request and the selection unchanged; an unlisted letter is ignored and the popup stays open
- AND `v` does nothing when no selected thread can be moved (no selection, Outbox, Drafts, Trash, Junk, search results with TRASH or SPAM), when no row qualifies, or while the search field has focus

**F03-AC6: Move from Sent touches only sent messages**
- GIVEN a thread selected in Sent with two of the user's sent messages and one unread received message in the Inbox
- WHEN the user moves it to a sort label
- THEN only the two sent messages get the label (and lose INBOX and the other sort labels); the received message keeps INBOX and UNREAD and is not modified; the thread stays in Sent

**F03-AC6b: Thread stays in its folder**
- GIVEN a thread selected in Archive or in search results
- WHEN the user moves it to a sort label
- THEN it stays in the list with its labels updated (and, outside Sent, marked read); the selection is unchanged

**F03-AC7: Multi-select across accounts, some unmovable**
- GIVEN three threads from two accounts are selected, plus a search-result thread tagged TRASH
- WHEN the user moves them to a sort label
- THEN each movable thread is modified in its own account using that account's label IDs, the TRASH thread is not modified and stays listed, the moved threads stay listed with updated labels, one Undo covers only the moved threads, and the selection is unchanged. (From a folder where moved threads leave, selection follows the next-row rule instead.)

**F03-AC8: Failure rolls back (edge case)**
- GIVEN Gmail rejects the change for one thread
- WHEN the user moves it
- THEN it reappears with its selection restored, the error is shown as other mutation errors are, and no Undo is registered for it. If a thread's first call succeeds and a later one fails, the same applies; Postie does not revert the first call, and the next sync shows Gmail's actual state

**F03-AC9: Undo**
- GIVEN an accepted move (banner "Conversation moved to Y" / "2 conversations moved to Y") of two threads, one with one unread and one read message
- WHEN the user presses ⌘Z (Undo name "Move")
- THEN every modified message's INBOX, sort-label and UNREAD state is what it was before (the unread message is unread again, the read one stays read) and the threads return to the original folder

## 4. Approach (fit with the existing code)
- **Design:** follow the archive/trash pipeline: `InboxModel.remove(_ keys:archiving:)` (`Models/InboxModel.swift:290`) → `MailHub.remove` → `GmailReaderStore.mutate` → `MailRemovalUndo`, per thread, so each has its own optimistic hide, rollback and receipt. New `InboxModel.move(keys, to:)`, `MailHub.move`, `MailHub.canMove(_:)` (modelled on `canTrash`, `Gmail/MailHub.swift:669`, with the folder and TRASH/SPAM rules). `GmailReaderStore` gets `labelIDs() async -> [String: String]?` (cast `api as? any GmailLabelListing`, like `userLabelNames()`), resolved per account on `v` before the popover opens. Look names up with `name.lowercased()`; INBOX and UNREAD are system IDs used literally. The popover is a new `Views/MoveToLabelView.swift`, opened by `.onKeyPress` on the focused list in `Views/ConversationListView.swift` (`listIsFocused` is a `@FocusState` owned by `GmailInboxView.swift:13` and passed in). Nearest patterns: `Views/ContactSuggestionsView.swift:36` (`.onKeyPress` for ↑/↓/Return/Escape) and `Views/HTMLEditor.swift:139` (`.popover`).
- **Mutation:** `GmailMutating.modifyMessages(ids:add:remove:)` (ID-based, one `messages/batchModify` POST; new, endpoint confirmed by a phase-1 test against `FixtureTransport`/`ArchiveFixtureTransport` recording path and body). Per thread, up to two calls outside Sent: received messages (add + remove), then sent messages (remove only); one call in Sent (sent messages only). Use `retryTransportErrors: true` like `archive`; the existing `post(path:body:)` takes `[String: [String]]`, which fits `ids`, `addLabelIds`, `removeLabelIds`. Thread-level `/threads/{id}/modify` (`Gmail/GmailAPI.swift:349`) cannot skip drafts or give the two sets different changes. A pure helper `GmailConversation.moved(to targetID: String, sortIDs: Set<String>, fromSent: Bool) -> GmailConversation` (new, in a `GmailModels` extension) applies the rules per message; it is the one source for the stay-or-leave check (`belongs(to:labelMap:)`, `Gmail/GmailSync.swift`, decided before the network call), the in-place update (reader rows, `selectedConversation`, `bodies`, `MailHub.updateSearchResult`) and the receipt. AC2, AC3 and AC6 are unit-tested on it directly.
- **Undo:** `MailRemovalReceipt` gains `kind: MailRemovalKind` (`archive`, `trash`, `move(to: String)`) in `Models/MailRemovalUndo.swift`, with `archiving` kept as a computed `kind == .archive` so existing call sites and tests compile; the banner icon for `.move` is `folder.fill` (`Views/MailUndoNotice.swift:34`); `restoreRemoval` (`Gmail/GmailReaderStore.swift:312`), `actionName` and `confirmation` switch over it, and `.move` never calls `untrash` or `setLabel("INBOX")`. A move's receipt stores `priorLabels: [messageID: Set<String>]` for every message modified, limited to INBOX, UNREAD and the account's sort-label IDs. The inverse groups messages with an identical prior set and sends one `modifyMessages` per group: add = the set, remove = (INBOX ∪ UNREAD ∪ sort IDs) − the set.
- **Impacted code:** `Gmail/GmailAPI.swift`, `Gmail/GmailReaderStore.swift`, `Gmail/MailHub.swift`, `Models/InboxModel.swift`, `Models/MailRemovalUndo.swift`, `Models/PinnedLabels.swift`, `Models/SelectionRegressionMail.swift` (`modifyMessages` finds the thread owning each message ID, applies add/remove per message and records the change as `archive` does, or a refresh brings the thread back; conforms to `GmailLabelListing` returning the four sort labels), `Views/ConversationListView.swift`, `Views/MoveToLabelView.swift` (new), `Views/MailUndoNotice.swift`, `docs/FUTURE.md`, `Localizable.xcstrings` ("Move to", row titles, banner), tests `Tests/MoveToLabelTests.swift` (new), `Tests/GmailMutationTests.swift`, `Tests/ControlledRemovalAPI.swift` (injected per-account label map, recorded calls), `Tests/MailHubTests.swift`, `Tests/InboxAutoReadTests.swift`, `Tests/MailUndoOrderingTests.swift`.
- **Data / contracts:** no schema change; cached membership follows the optimistic update and the next sync.
- **Dependencies:** F02 (in `dev`); no new libraries.
- **Alternatives considered:** a menu command with `v` as key equivalent (a bare letter would fire while typing); thread-level `/modify` (relabels drafts and cannot split received from sent).

## 5. Norms and safeguards
- **Conventions:** copy the nearest pattern (CLAUDE.md); `String(localized:)`; no logging of mail content, addresses or tokens.
- **Security / privacy:** existing `gmail.modify` scope; nothing stored.
- **Upstream fit:** fork-only.

## 6. Verification matrix

| AC | Verification | Test / check | Runs in |
|---|---|---|---|
| F03-AC1 | Unit test + manual | `MoveToLabelTests/optionsListed`; manual steps | phase gate, ship |
| F03-AC2 | Unit test | `MoveToLabelTests/moveToSortLabel` (received, sent, draft calls) | phase gate |
| F03-AC3 | Unit test | `MoveToLabelTests/moveToInboxRemovesEverySortLabel` (parameterised over label combinations) | phase gate |
| F03-AC4 | Unit test | `MoveToLabelTests/unavailableAndOwnFolderOmitted` | phase gate |
| F03-AC5 | Unit test + manual | `MoveToLabelTests/canMoveRules`; manual steps | phase gate, ship |
| F03-AC6 | Unit test | `MoveToLabelTests/moveFromSentTouchesOnlySent` | phase gate |
| F03-AC6b | Unit test | `MoveToLabelTests/staysInFolderAndSearch` | phase gate |
| F03-AC7 | Unit test | `MoveToLabelTests/multiAccountSomeUnmovable` | phase gate |
| F03-AC8 | Unit test | `MoveToLabelTests/failureRollsBack` (incl. second call rejected) | phase gate |
| F03-AC9 | Unit test | `MoveToLabelTests/undoRestoresPerMessageState` | phase gate |

Manual steps (`-PostieSelectionRegression`; all four labels pinned in Settings, the default): 1. Select a thread in Inbox, list focused. 2. Press `v`: popover "Move to" with rows Messages, Services, Community, Notes, first row highlighted; selection does not jump to a row starting with "v". 3. Press `x`: popover stays. 4. Press Escape: closes, thread still selected. 5. Click the search field, type `v`: `v` is typed, no popover. 6. Select a thread in Trash, press `v`: nothing. 7. Choose Messages; the thread leaves the Inbox list and selection moves to the next row. 8. Run `GmailSelectionRegressionTests`.

## 7. Open questions
- [ ] A mixed selection filters rather than disabling `v` (archive and trash disable); the popover uses only movable threads' accounts. (best guess)

## 8. Decision log
- 2026-12-08 v0.1: initial draft. Adam: exclusive move; Inbox drops the four labels; options only when pinned; multi-select, Undo and search results in scope.
- 2026-12-09 v0.2: after critique round 1. Own-folder option hidden; search results stay; Inbox drops all four labels; moving marks read. Added `canMove`, per-account label resolution, `MailRemovalKind`, strings, popup keys, manual steps; rebased onto `dev`.
- 2026-12-09 v0.3: Undo restores UNREAD; a mixed selection moves the movable threads.
- 2026-12-09 v0.4: after critique round 2. Adam: "received only" means sent messages are never moved out of Sent; late replies are not moved; no preference on post-move selection (usual next row); label rules apply to any sort label, not only Notes. Resolved with the critique's split: add to received messages only, remove INBOX and sort labels from all non-draft messages, never touch SENT or DRAFT. Per-thread `modifyMessages`, per-message undo receipt, harness conformance, `.popover`.
- 2026-12-09 v0.5: after critique round 3. Adam: moving from Sent changes only the user's sent messages and leaves the rest of the thread alone (deleting only sent messages is a future item); a failed second call is left for the next sync; selection stays as it is when no moved thread leaves the list. Added: `canMove` skips local drafts and threads with nothing to change, shared `moved(...)` helper, `archiving` shim, harness details, search-scope rule.
- 2026-12-09 v0.5 APPROVED by Adam. Critique round 3 was READY WITH CAVEATS; the caveats are in v0.5; further critique waived.

## Shipped
2026-12-09, local fork only (no upstream PR).

**What changed for the user:** with the message list focused, `v` opens a "Move to" popover (Inbox `i`, Messages `m`, Services `s`, Community `c`, Notes `n`). Choosing a row files the selected conversations there and marks them read. Rows that are unpinned, missing from an account, or the open folder are hidden. Works for multi-selection across accounts, in Sent (touches only sent messages) and on search results. Failures roll back, and ⌘Z (banner "Conversation moved to Y") restores each message's Inbox, sort-label and unread state.

| AC | Verified by |
|---|---|
| AC1 | `MoveToLabelTests/optionsListed`, `keyHandling`; manual |
| AC2 | `moveToSortLabelRules`, `moveToSortLabelLeavesInbox` |
| AC3 | `moveToInboxRemovesEverySortLabel`, `moveToInboxLeavesLabelFolder` |
| AC4 | `unavailableAndOwnFolderOmitted`, `unloadableAccount` |
| AC5 | `escapeAndUnlistedLetters`, `canMoveRules`, `canMoveSearchResults`, `canMoveLocalDraft`; manual (search field) |
| AC6 | `moveFromSentTouchesOnlySent`, `moveFromSentStaysInSent` |
| AC6b | `staysInFolderAndSearch` |
| AC7 | `multiAccountSomeUnmovable`, `multiSelectLeavesFolder` (single-Undo-excludes-unmovable clause not asserted directly) |
| AC8 | `failureRollsBack`, `secondCallFailureIsLeftForSync` |
| AC9 | `undoRestoresPerMessageState`, `undoStrings`, `undoOutlivesBanner` |

**Manual checks:** spec steps 1-8 confirmed by Adam in the `-PostieSelectionRegression` harness (2026-12-09). Verifier: FEATURE COMPLETE. Gate red only on the two known baselines (`mimeStructure`, `insertedNotification`).
