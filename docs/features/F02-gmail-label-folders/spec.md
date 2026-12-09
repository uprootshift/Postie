# F02: Gmail label folders in the sidebar

- **Status:** SHIPPED
- **Version:** v0.4
- **Owner:** Adam Morris
- **Branch:** feature/F02-gmail-label-folders
- **Related:** fork-only (no upstream PR). Built on `dev`; independent of F01 (light message panels). Critique: `critique.md` (rounds 1 to 3).

## 1. Problem and outcome
- **User story:** As a Postie user who sorts mail into Gmail labels (Messages, Services, Community, Notes), I want those labels in the sidebar so that I can open each one and read the mail filed under it, across all my accounts.
- **Why now:** Personal workflow; the same four labels exist in every account.
- **Success looks like:** Out of the box the sidebar reads Inbox, Drafts, Outbox, Sent, Archive, Junk, Trash, Messages, Services, Community, Notes. Clicking a label lists the threads that carry it, from every signed-in account, merged newest first.

Terms: a "label folder" is a sidebar item backed by a Gmail user label chosen by its full name (nested labels are `Parent/Child`). System folders are the existing `Mailbox` cases.

## 2. Scope
### In scope
- Label folders in the sidebar after Trash (so existing folder shortcuts do not move), in the user's chosen order, each with a line-art SF Symbol.
- Default pinned set: Messages, Services, Community, Notes, with fitting icons; any other label uses a generic tag icon.
- A General settings section listing the user labels found across the signed-in accounts (nested labels included, shown with full path) to pin, unpin and reorder.
- Pinned labels are always shown; one no account has is an empty folder.
- Matching: exact full name, case-insensitive ("Notes" never matches "Projects/Notes"). Accounts without the label are skipped.
- Listing, caching, paging, refresh, search-within-folder and the Mailbox menu for label folders.

### Non-goals (explicitly NOT doing)
- Applying, removing, creating, renaming or deleting labels in Gmail from Postie.
- Unread-count badges, Dock badge or `sidebarBadges` changes for label folders.
- A collapsible tree for nested labels (a flat list with the full path as the title).
- Label colours, or Gmail system labels (Starred, Important, Chats, Categories) as folders.
- Per-account sidebars; remembering the selected folder across launches (stays Inbox, as today).
- Changing how Inbox, Archive and the other system folders are queried.
- Archive stays Inbox-only (disabled in label folders, as today); trash is allowed there, and Undo restores the thread.

## 3. Acceptance criteria

**F02-AC1: Default sidebar and menu**
- GIVEN no stored pin list
- WHEN the main window shows
- THEN the sidebar and Mailbox menu order is Inbox, Drafts, Outbox, Sent, Archive, Junk, Trash, Messages, Services, Community, Notes; the label icons are `bubble.left.and.bubble.right`, `wrench.and.screwdriver`, `person.2`, `note.text` (none filled); ⌘1…⌘7 are unchanged, Messages is ⌘8, Services ⌘9, the others have none

**F02-AC2: Open a label folder**
- GIVEN two accounts that both have a label named "Services" with threads on it
- WHEN the user selects "Services"
- THEN the list shows exactly the threads carrying that label in either account, merged newest first, and the title is "Services"

**F02-AC3: Account without the label (edge case)**
- GIVEN account A has "Notes" and account B does not
- WHEN the user selects "Notes"
- THEN A's threads show, B makes no `threads` request for it, B shows no error, the load finishes on the first and on a second refresh, and a label no account has shows the placeholder "No conversations labelled <title>" with the label icon

**F02-AC4: Choose and order labels**
- GIVEN the accounts have user labels, including nested ones such as "Projects/Notes"
- WHEN the user opens Settings, pins "Receipts" and "Projects/Notes", unpins "Community" and moves "Notes" above "Messages"
- THEN the sidebar updates without a restart (titles show the full path), the choice survives relaunch, and system labels never appear in the picker

**F02-AC5: Membership stays correct after sync**
- GIVEN a label folder is cached and open
- WHEN Gmail history reports a thread gaining or losing that label
- THEN after the refresh the thread appears or disappears in that folder, and other folders are unaffected

**F02-AC6: Search is scoped**
- GIVEN a label folder is open
- WHEN the user searches for a term
- THEN only threads with that label that match are listed; clearing the search returns the folder list

**F02-AC7: Unpin purges the cache (edge case)**
- GIVEN a label folder has cached threads
- WHEN the user unpins it
- THEN any running sync is cancelled first, its local cache rows (`folderState`, `folderEntries`) are removed for every account, nothing changes in Gmail, and if it was selected the window falls back to Inbox with no error

**F02-AC8: A deleted label cannot break Inbox sync (edge case)**
- GIVEN a cached label folder whose label was deleted in Gmail
- WHEN the account's history expires and it rebuilds
- THEN Inbox and the other folders still sync, the stale label is skipped (no `threads` request) and its cache rows are removed; if it is deleted mid-session with a stale map, at most one failed `threads` request and one `labels.list` reload happen, then it counts as missing and is purged

**F02-AC9: Relaunch sync keeps label folders (edge case)**
- GIVEN Inbox and "Notes" are cached from an earlier session and the label map is not loaded yet
- WHEN an Inbox incremental sync changes a thread that carries "Notes"
- THEN the thread is still in Notes afterwards

## 4. Approach (fit with the existing code)
- **`Mailbox` shape (decided):** `Mailbox` (`Postie/Models/MailModels.swift:3`) gains `case label(String)` (the full Gmail label name). It drops synthesized `String`/`CaseIterable` and hand-writes `rawValue` and `init?(rawValue:)`: system folders keep today's strings so cached rows load, labels use `label:<name>`. `static let system: [Mailbox]` replaces `allCases` at `MailComponents.swift:139`, `MailCommands.swift:69`, `Tests/GmailAPITests.swift:23`, `Tests/GmailUnreadCountTests.swift:73`. `title` and `symbol` are hand-written switches; `id`, `Hashable`, `Sendable` stay. Other `rawValue` and `Mailbox(rawValue:)` users: `GmailCache.swift:325,356`, `GmailSync.swift:165`, `Tests/GmailSyncTests.swift:405`.
- **Folder list:** sidebar and menu iterate `Mailbox.system` plus the pinned labels, in that order. `MailCommands.swift:33` already turns an index into ⌘1…⌘9, so only the list changes.
- **Label IDs live in `GmailAPI`:** user labels have per-account IDs (`Label_123`). The per-account `GmailAPI` actor keeps `labelIDs: [String: String]?` (lowercased full name to ID), loaded lazily by `labels.list` (`fields=labels(id,name,type)`, `type == "user"`, beside `labels/INBOX` ~line 223) the first time a label folder is listed or searched, or `labelIDs()` is called; it goes away with the API instance on sign-out or reset. New `GmailLabelListing` protocol (like `GmailSearching`): `userLabels()` for the picker, `labelIDs()` for the coordinator. In `threads(in:matching:pageToken:)` (`GmailAPI.swift:171`) a `.label` whose name is not in the map returns an empty `GmailPage` before any query is built, for listing and search alike (a missing label must never widen a search to the whole mailbox). On a 400/404 for a label folder it reloads `labels.list` once; if the label is gone it counts as missing.
- **Into sync:** `belongs(to:)` runs inside `GmailCache.applySync`'s write, so `GmailSyncBatch` carries `labelMap: [String: String]` (lowercased name to ID) and `belongs(to:labelMap:)` uses it: `.label(name)` is a member when `labelMap[name.lowercased()]` is in the conversation's `labelIDs` and `labelIDs` is disjoint from SPAM/TRASH. The coordinator casts `api as? any GmailLabelListing` (as `GmailReaderStore.init` does for `GmailSearching`); non-conformers get an empty map; `SyncTestAPI` conforms. It reads `labelIDs()` AFTER taking the snapshots (so a mid-snapshot reload is reflected) whenever `cache.cachedMailboxes()` has a label folder or the requested folder is one. If `labelIDs()` throws, the sync fails with that error like any other request: no batch, no purge. An empty map is used only for non-conformers.
- **Missing and stale labels:** an unresolved requested label is re-snapshotted as an empty `GmailPage` on every `perform` (no request), so `synchronize` (`GmailSync.swift:94`) ends and the folder shows empty. In `applySync`, a `.label` folder that is missing from `labelMap` AND not in `batch.snapshots` is purged (rows deleted in the same write); a folder snapshotted in this batch keeps its row, even when empty. A label the reload found missing is dropped from `batch.snapshots`, so it is purged. `rebuild` (`GmailSync.swift:157`) has no pinned filter: unpinning cancels sync and purges first.
- **Pins:** `PinnedLabels`, a `RawRepresentable<String>` value type (JSON `[String]`, default the four names), read with `@AppStorage(SettingsKey.pinnedLabels)` by `GeneralSettings`, `MailCommands` and `MailboxSidebar` itself (smaller diff than threading it through `GmailInboxView`, as `ConversationListView.swift:6` does for its settings). `MailHub.setPinnedLabels(_:)` is the only writer: it cancels each reader's sync (new `GmailReaderStore` method, since `synchronizer` is private), purges removed keys for every session (new `GmailCacheSession.purge(mailbox:)`), falls back to Inbox if needed, then writes the value. `SettingsView` passes `hub` to `GeneralSettings`, including its `#Preview` (`SettingsView.swift:172`). The stored string is used exactly; the picker de-duplicates names case-insensitively.
- **Picker offline or signed out:** pinned names plus labels found this session.
- **Impacted code:** `MailModels.swift`, `GmailAPI.swift`, `GmailSync.swift`, `GmailCache.swift`, `GmailReaderStore.swift`, `MailHub.swift`, `MailComponents.swift`, `MailCommands.swift`, `SettingsView.swift`, `ConversationListView.swift` (label empty state, ~line 212), `MailComponents.swift` (`MailboxSidebar` reads the pins), `Localizable.xcstrings`, and the test fakes in §6.
- **Data / contracts:** no schema change (folder keys are strings); one UserDefaults key; one read-only Gmail call (existing mail scope).
- **Dependencies:** none.
- **Alternatives considered:** `q=label:Name` rejected: it matches nested labels and cannot back `belongs(to:)`. Keying folders by label ID rejected: makes `Mailbox` per account, conflicting with `MailHub.changeMailbox`. Fixed four labels rejected by Adam.

## 5. Norms and safeguards
- **Conventions:** `String(localized:)` for UI text; `Log` categories with no content, addresses or tokens (CLAUDE.md); typed errors; copy the nearest folder code.
- **Security / privacy:** label names are user data; never log them.
- **Performance budget:** no label work until a label folder is cached or opened; then one `labels.list` per account per session (plus one retry on a 400/404) and one extra snapshot on rebuild, like other cached folders.
- **Upstream fit:** fork-only; keep the diff small.

## 6. Verification matrix

| AC | Verification | Test / check | Runs in |
|---|---|---|---|
| F02-AC1 | Unit test + manual | `MailboxFoldersTests` (order, symbol names, shortcut indices); launch with no pins, check the 11 items and icons | phase gate, ship |
| F02-AC2 | Unit test | `GmailLabelFolderTests` two-account merge with two `HubAPI`s conforming to `GmailLabelListing` (`MailHubTests.swift`) | phase gate |
| F02-AC3 | Unit test | no `threads` request for the account without the label (`FixtureTransport.requests`), `refresh()` finishes twice, `mailboxError` nil, placeholder text | phase gate |
| F02-AC4 | Unit test + manual | `PinnedLabelsTests` encode/decode, default, order; Settings by hand incl. nested label | phase gate, ship |
| F02-AC5 | Unit test | `SyncTestAPI` (`GmailSyncTests.swift`) + `GmailCache.inMemory()`: label added/removed, trashed thread stays out | phase gate |
| F02-AC6 | Unit test | search carries the label ID; unresolved label returns an empty page | phase gate |
| F02-AC7 | Unit test | unpin cancels sync, deletes rows, hub falls back to Inbox | phase gate |
| F02-AC8 | Unit test | `SyncTestAPI`: rebuild with a deleted cached label still syncs Inbox; stale map: one 400 then one labels reload, rows purged; `labelIDs()` throwing fails the sync and keeps the rows | phase gate |
| F02-AC9 | Unit test | `SyncTestAPI`: Inbox incremental sync keeps a Notes thread in Notes | phase gate |

Tests use `FixtureTransport` (only for the `labels.list` request shape and request recording), `HubAPI`, `SyncTestAPI`, `GmailCache.inMemory()`, `MemoryAccountVault`; no network or Keychain. Production fakes (`SelectionRegressionMail`, `GmailInboxPreviews`) need not conform.

## 7. Open questions
- [x] Confirm the icons look right. Closed 2026-12-08: Adam confirmed the outline icons look right.

## 8. Decision log
- 2026-12-08 v0.1: initial draft. Label source = picker from account labels; missing label = skip account; no badges.
- 2026-12-08 v0.2: after critique round 1. Adam: pinned labels always shown (empty if absent); unpin purges the local cache only; nested labels pickable, full path in the sidebar; label folders go AFTER Trash so no existing shortcut moves (replaces "renumber to sidebar order"). Decided `Mailbox.label(String)` shape, batch-carried label IDs, missing/stale label rules, `GmailLabelListing`, `PinnedLabels` storage. Added AC7 (unpin purge) and AC8 (deleted label).
- 2026-12-08 v0.3: after critique round 2. Adam: the label map lives in `GmailAPI`; trashing from a label folder stays allowed; picker offline = pinned names plus labels found this session. Added: unresolved requested label writes an empty snapshot (sync terminates), full map in every batch with purge of unresolved folders (relaunch bug, new AC9), SPAM/TRASH excluded from membership, `MailHub.setPinnedLabels` as the only writer with cancel-then-purge, mid-session label deletion handling, test fakes named, label empty state text.
- 2026-12-08 v0.4: after critique round 3. Adam: drop the "not pinned" filter in `rebuild` (cancel-then-purge is enough). Fixed: purge exempts folders in `batch.snapshots` and the open unresolved label is re-snapshotted empty every `perform` (AC3 refreshes twice); map read after snapshots; `labelIDs()` failure fails the sync with no purge; coordinator casts to `GmailLabelListing`; `belongs(to:labelMap:)`; `MailboxSidebar` reads pins itself; named the reader-cancel and `purge(mailbox:)` hooks.
- 2026-12-08 v0.4 APPROVED by Adam. Critique round 3 was NOT READY on one self-inflicted conflict, which v0.4 fixes; further critique waived.

## Shipped
Postie's sidebar and Mailbox menu now show Gmail label folders after Trash (default Messages, Services, Community, Notes, outline icons). Each lists that label's threads merged across accounts, with search, an empty state, and correct membership after sync. Settings > General has a picker to pin, unpin and reorder labels (nested labels by full path); unpinning purges the local cache only. Gate 2026-12-08: build green; only baseline `ConversationListLayoutTests/insertedNotification` fails (`mimeStructure` passes with `TEST_RUNNER_TZ=UTC`). Verifier: PHASE COMPLETE.

| AC | Verified by |
|---|---|
| AC1 | `MailboxFoldersTests.defaultOrderAndShortcuts`; manual icons and sidebar order confirmed by Adam |
| AC2 | `MailHubTests.labelFolderMergesAccountsNewestFirst` |
| AC3 | `GmailLabelAPITests.missingLabelMakesNoThreadsRequest`, `GmailSyncTests.unresolvedRequestedLabelFinishesTwice`, `ListPlaceholderTests.labelFolderEmptyState` |
| AC4 | `PinnedLabelsTests`, `MailHubTests.availableLabelsMergeAccountsAndExcludeSystem`; Settings by hand, confirmed by Adam |
| AC5 | `GmailSyncTests.labelGainAndLossUpdatesFolder`, `trashedLabelledThreadStaysOutOfFolder` |
| AC6 | `GmailLabelAPITests.listingAndSearchUseTheLabelID`, `unresolvedLabelSearchIsEmpty` |
| AC7 | `MailHubTests.unpinCancelsSyncThenPurges`, `unpinSelectedLabelFallsBackToInbox` |
| AC8 | `GmailSyncTests.rebuildSurvivesDeletedLabel`, `midSessionDeletedLabelIsPurged`, `failedLabelListKeepsRows`; `GmailLabelAPITests.staleLabelReloadsOnce` |
| AC9 | `GmailSyncTests.relaunchSyncKeepsLabelFolderThreads` |

Verifier note (optional follow-up): no hub test mixes an account with the label and one without it to assert no `mailboxError` on the missing side.
