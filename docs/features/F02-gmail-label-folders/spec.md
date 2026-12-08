# F02: Gmail label folders in the sidebar

- **Status:** IN-REVIEW
- **Version:** v0.2
- **Owner:** Adam Morris
- **Branch:** feature/F02-gmail-label-folders
- **Related:** fork-only (no upstream PR). Built on `dev`; independent of F01 (light message panels). Critique: `critique.md` (round 1).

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
- THEN A's threads show, B makes no `threads` request for it, B shows no error, and a pinned label that no account has shows the empty-folder placeholder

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
- THEN its local cache rows (`folderState`, `folderEntries`) are removed for every account at once, nothing changes in Gmail, and if it was selected the window falls back to Inbox with no error

**F02-AC8: A deleted label cannot break Inbox sync (edge case)**
- GIVEN a cached label folder whose label was deleted in Gmail
- WHEN the account's history expires and it rebuilds
- THEN Inbox and the other folders still sync, the stale label is skipped (no `threads` request) and its cache rows are removed

## 4. Approach (fit with the existing code)
- **`Mailbox` shape (decided):** `Mailbox` (`Postie/Models/MailModels.swift:3`) gains `case label(String)` (the full Gmail label name). It drops synthesized `String`/`CaseIterable` and hand-writes `rawValue` and `init?(rawValue:)`: system folders keep today's strings so cached rows load, labels use `label:<name>`. `static let system: [Mailbox]` replaces `allCases` at `MailComponents.swift:139`, `MailCommands.swift:69`, `Tests/GmailAPITests.swift:23`, `Tests/GmailUnreadCountTests.swift:73`. `title` and `symbol` are hand-written switches; `id`, `Hashable`, `Sendable` stay. Other `rawValue` and `Mailbox(rawValue:)` users: `GmailCache.swift:325,356`, `GmailSync.swift:165`, `Tests/GmailSyncTests.swift:405`.
- **Folder list:** sidebar and menu iterate `Mailbox.system` plus the pinned labels, in that order. `MailCommands.swift:33` already turns an index into ⌘1…⌘9, so only the list changes.
- **Label IDs:** user labels have per-account IDs (`Label_123`). New `GmailLabelListing` protocol (like `GmailSearching`), implemented by `GmailAPI` beside `labels/INBOX` (~line 223): `labels.list` with `fields=labels(id,name,type)`, keeping `type == "user"`. Fakes (`GmailTestSupport.swift`, `SelectionRegressionMail`, `GmailInboxPreviews`) need not conform; the default returns no labels. `FixtureTransport` gets a `labels` case.
- **Who owns the map:** `GmailReaderStore` holds each account's name-to-ID map (lowercased name key), fills it on first need, and clears it on sign-out or account reset.
- **Into sync:** `belongs(to:)` runs inside `GmailCache.applySync`'s write with no API access, so `GmailSyncBatch` carries `labelIDs: [String: String]`, filled by the coordinator from the reader's map, and `belongs(to:labelIDs:)` uses it. A label with no ID is never a member.
- **Missing and stale labels:** a label folder the account does not have returns an empty page without calling `threads`; never an error. `GmailSyncCoordinator.rebuild` (`GmailSync.swift:161`) snapshots only label folders that are pinned and resolved. Unpin, or a label vanishing from `labels.list`, deletes that key's `folderState` and `folderEntries` rows.
- **Pins:** `PinnedLabels`, a small `RawRepresentable<String>` value type (JSON-encoded `[String]`, default the four names), read with `@AppStorage(SettingsKey.pinnedLabels)` in `GeneralSettings` and the sidebar's parent. Tests cover encode/decode and the default, not `UserDefaults.standard`.
- **Impacted code:** `MailModels.swift`, `GmailAPI.swift`, `GmailSync.swift`, `GmailCache.swift`, `GmailReaderStore.swift`, `MailHub.swift` (pinned list, Inbox fallback, purge on unpin), `MailComponents.swift`, `MailCommands.swift`, `SettingsView.swift`, `Localizable.xcstrings`, and the test fixtures above.
- **Data / contracts:** no schema change (folder keys are strings); one UserDefaults key; one read-only Gmail call (existing mail scope).
- **Dependencies:** none.
- **Alternatives considered:** `q=label:Name` rejected: it matches nested labels and cannot back `belongs(to:)`. Keying folders by label ID rejected: makes `Mailbox` per account, conflicting with `MailHub.changeMailbox`. Fixed four labels rejected by Adam.

## 5. Norms and safeguards
- **Conventions:** `String(localized:)` for UI text; `Log` categories with no content, addresses or tokens (CLAUDE.md); typed errors; copy the nearest folder code.
- **Security / privacy:** label names are user data; never log them.
- **Performance budget:** no work until a label folder is first opened in a session; after that one extra snapshot on rebuild, like other cached folders. One `labels.list` per account per session.
- **Upstream fit:** fork-only; keep the diff small.

## 6. Verification matrix

| AC | Verification | Test / check | Runs in |
|---|---|---|---|
| F02-AC1 | Unit test + manual | `MailboxFoldersTests` (order, symbol names, shortcut indices); launch with no pins, check the 11 items and icons | phase gate, ship |
| F02-AC2 | Unit test | `GmailLabelFolderTests` two-account merge (`FixtureTransport`) | phase gate |
| F02-AC3 | Unit test | no `threads` request for the account without the label (`FixtureTransport.requests`), `mailboxError` nil | phase gate |
| F02-AC4 | Unit test + manual | `PinnedLabelsTests` encode/decode, default, order; Settings by hand incl. nested label | phase gate, ship |
| F02-AC5 | Unit test | history fixture adds/removes the label | phase gate |
| F02-AC6 | Unit test | search query carries the label ID | phase gate |
| F02-AC7 | Unit test | unpin deletes cache rows, hub falls back to Inbox | phase gate |
| F02-AC8 | Unit test | rebuild with a deleted cached label still syncs Inbox | phase gate |

Tests use `FixtureTransport`, `GmailCache.inMemory()`, `MemoryAccountVault`; no network or Keychain.

## 7. Open questions
- [ ] Confirm the icons exist on macOS 26 and look right (Adam, before build; check in the AC1 manual step).
- [ ] Settings picker while offline or signed out: guess is pinned names plus labels found this session (phase for the picker).

## 8. Decision log
- 2026-12-08 v0.1: initial draft. Label source = picker from account labels; missing label = skip account; no badges.
- 2026-12-08 v0.2: after critique round 1. Adam: pinned labels always shown (empty if absent); unpin purges the local cache only; nested labels pickable, full path in the sidebar; label folders go AFTER Trash so no existing shortcut moves (replaces "renumber to sidebar order"). Decided `Mailbox.label(String)` shape, batch-carried label IDs, missing/stale label rules, `GmailLabelListing`, `PinnedLabels` storage. Added AC7 (unpin purge) and AC8 (deleted label).
