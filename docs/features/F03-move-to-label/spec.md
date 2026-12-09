# F03: Move to label shortcut (v)

- **Status:** DRAFT
- **Version:** v0.1
- **Owner:** Adam Morris
- **Branch:** feature/F03-move-to-label (stacked on `feature/F02-gmail-label-folders`, not `dev`; see Open questions)
- **Related:** fork-only (no upstream PR). Depends on F02 (`PinnedLabels`, `GmailLabelListing`). F02 non-goal "applying or removing labels" is lifted here, for exactly the four default labels.

## 1. Problem and outcome
- **User story:** As a Postie user who files mail into Messages, Services, Community and Notes, I want to press `v` on a selected conversation and pick a destination from a small popup so that I can sort mail from the keyboard without leaving Postie.
- **Why now:** F02 shows those labels as folders but mail can only be filed in Gmail itself.
- **Success looks like:** Select a thread, press `v` then a letter (`m`, `s`, `c`, `n`, `i`); the thread leaves its folder and appears in the chosen one.

Terms: the "sort labels" are Messages, Services, Community, Notes (fixed). A "move" is exclusive: it sets the thread's membership among Inbox and the sort labels to exactly the chosen one.

## 2. Scope
### In scope
- `v` in the conversation list, with one or more threads selected, opens a popup over the list with: Inbox (`i`), Messages (`m`), Services (`s`), Community (`c`), Notes (`n`). Each row shows its letter.
- Choose by click, by pressing the letter, or Return on a highlighted row. Escape closes the popup and changes nothing.
- Move to a sort label: add that label, remove INBOX and the other three sort labels. Other labels (Starred, Receipts, ...) are untouched.
- Move to Inbox: add INBOX, remove all four sort labels.
- A sort label is listed only if it is currently pinned in Settings (F02). Inbox is always listed. A pinned label the thread's account lacks is also not listed (it cannot be applied there).
- Works on multi-selection, on search results, and in every folder except Outbox and Drafts.
- Registers one Undo (⌘Z) per action that restores each thread's prior INBOX and sort-label membership; the thread leaves the list at once if it no longer belongs in the current folder (optimistic, rolled back on failure), as archive does.

### Non-goals (explicitly NOT doing)
- Configurable options, letters or shortcut; labels beyond the four plus Inbox; creating labels.
- A menu bar item, toolbar button or context-menu entry (shortcut and popup only).
- Moving to Archive, Junk or Trash, or adding a label while keeping Inbox.
- `v` while the search field, composer or the detail pane has focus.
- Changing F02 pinning, sidebar, or sync rules.
- Unread counts or Dock badge changes.

## 3. Acceptance criteria

**F03-AC1: Open the popup**
- GIVEN the list pane has focus and one or more movable threads are selected
- WHEN the user presses `v`
- THEN a popup appears over the list titled with the move action, listing Inbox then the available sort labels in the order Messages, Services, Community, Notes, each with its letter

**F03-AC2: Move by letter or click**
- GIVEN the popup is open on a thread in Inbox that carries no sort label
- WHEN the user presses `s` (or clicks Services)
- THEN Gmail receives add Services, remove INBOX, remove Messages, Community, Notes for that thread, the popup closes, and the thread leaves the Inbox list

**F03-AC3: Move to Inbox**
- GIVEN a thread labelled Notes (not in Inbox) is selected in the Notes folder
- WHEN the user presses `v` then `i`
- THEN Gmail receives add INBOX, remove Messages, Services, Community, Notes; the thread leaves the Notes list and appears in Inbox

**F03-AC4: Unavailable labels are omitted (edge case)**
- GIVEN Community is unpinned in Settings and the selected thread's account has no "Notes" label
- WHEN the user presses `v`
- THEN the popup lists Inbox, Messages, Services only; pressing `c` or `n` does nothing; if the other label exists in one selected thread's account but not another's, it is omitted

**F03-AC5: Cancel and non-applicable states**
- GIVEN the popup is open
- WHEN the user presses Escape or any letter not in the list
- THEN Escape closes it with no Gmail request; other letters are ignored and the popup stays open
- AND `v` does nothing with no selection, in Outbox or Drafts, or when the search field has focus

**F03-AC6: Multi-select and search results**
- GIVEN three threads from two accounts are selected, or a thread is selected in search results
- WHEN the user moves them to Messages
- THEN each thread is modified in its own account using that account's label ID for Messages; a search-result thread is removed from the results list as archive does

**F03-AC7: Failure rolls back**
- GIVEN Gmail rejects the modify for one thread
- WHEN the user moves it
- THEN that thread reappears in the list with its selection restored, an error is shown as other mutation errors are, and no Undo is registered for it

**F03-AC8: Undo**
- GIVEN a move of two threads was accepted
- WHEN the user presses ⌘Z
- THEN each thread's INBOX and sort-label membership returns to what it was before, and both reappear in the original folder

## 4. Approach (fit with the existing code)
- **Design:** a new `GmailMutating` method taking add/remove label names, resolved to IDs per account via `GmailLabelListing.labelIDs()` (the `/modify` call `setLabel` and `archive` already use, `Gmail/GmailAPI.swift`). `MailHub` gets a move entry point shaped like `remove(_:archiving:)` (`Gmail/MailHub.swift`); `InboxModel` gets a batch `move(keys, to:)` shaped like `remove(_ keys:archiving:)` with its receipt and undo (`Models/InboxModel.swift`, `Models/MailRemovalUndo.swift`). The popup is a new SwiftUI view in `Views/`, opened from `ConversationListView` via `.onKeyPress` on the focused `List` (`listIsFocused` already exists there).
- **Impacted code:** `Gmail/GmailAPI.swift` (protocol + actor), `Gmail/GmailReaderStore.swift` (optimistic mutate, as `archive`), `Gmail/MailHub.swift`, `Models/InboxModel.swift`, `Models/MailRemovalUndo.swift` (receipt generalised beyond archive/trash), `Models/PinnedLabels.swift` (read-only), `Views/ConversationListView.swift`, new `Views/MoveToLabelView.swift`, `Localizable.xcstrings`, test stubs `Tests/GmailMutationTests.swift`, `Tests/ControlledRemovalAPI.swift`.
- **Data / contracts:** no schema change. Sort-label names are a fixed constant (not the pin list). Cached membership is corrected by the optimistic update and the next sync (F02 membership rules).
- **Dependencies:** none.
- **Alternatives considered:** a toolbar/menu command with `v` as its key equivalent (rejected: a bare letter key equivalent in a menu fires while typing in text fields); adding Inbox to the label while keeping it (rejected by the user: moves are exclusive).

## 5. Norms and safeguards
- **Conventions:** copy the nearest pattern per CLAUDE.md; typed errors as in `GmailMutating`; no logging of label names tied to mail content, addresses or tokens.
- **Security / privacy:** uses the existing `gmail.modify` scope; no new data stored.
- **Upstream fit:** fork-only; no PR upstream.

## 6. Verification matrix

| AC | Verification | Test / check | Runs in |
|---|---|---|---|
| F03-AC1 | Unit test (option list) + manual check (popup renders) | `MoveToLabelTests/optionsListed` (new); manual: press `v` | phase gate / ship |
| F03-AC2 | Unit test | `MoveToLabelTests/moveToSortLabel` (new) | phase gate |
| F03-AC3 | Unit test | `MoveToLabelTests/moveToInbox` (new) | phase gate |
| F03-AC4 | Unit test | `MoveToLabelTests/unavailableLabelsOmitted` (new) | phase gate |
| F03-AC5 | Unit test (availability) + manual check (Escape, letters) | `MoveToLabelTests/notAvailableStates` (new); manual | phase gate / ship |
| F03-AC6 | Unit test | `MoveToLabelTests/multiAccountAndSearch` (new) | phase gate |
| F03-AC7 | Unit test | `MoveToLabelTests/failureRollsBack` (new) | phase gate |
| F03-AC8 | Unit test | `MoveToLabelTests/undoRestoresMembership` (new) | phase gate |

## 7. Open questions
- [ ] Base branch: F02 is not merged to `dev` (`dev` is 33 commits behind), so F03 is stacked on F02. Merge F02 first, or rebase onto `dev` after it lands? (Adam, before ship)
- [ ] Undo restores INBOX and sort-label membership only; a label added by Gmail filters in between is not touched. Acceptable? (best guess: yes)
- [ ] Popup on a selection mixing accounts where some lack a pinned label: omitted for all (AC4). Alternative: move only the threads whose account has it. (best guess: omit)
- [ ] Multi-select with one thread unmovable (e.g. a draft): `v` disabled for the whole selection, as archive/trash are. (best guess)
- [ ] Popup mechanism (SwiftUI `.popover` anchored to the list vs overlay) is for the phase plan; AC1 only requires it appears over the list.

## 8. Decision log
- 2026-12-08 v0.1: initial draft. Decided with Adam: exclusive move; Inbox drops the four labels; options shown only when pinned in Settings; multi-select, Undo and search results included.
