# F02: Gmail label folders in the sidebar

- **Status:** DRAFT
- **Version:** v0.1
- **Owner:** Adam Morris
- **Branch:** feature/F02-gmail-label-folders
- **Related:** fork-only (no upstream PR). Built on `dev`; independent of F01 (light message panels).

## 1. Problem and outcome
- **User story:** As a Postie user who sorts mail into Gmail labels (Messages, Services, Community, Notes), I want those labels in the sidebar so that I can open each one and read the mail filed under it, across all my accounts.
- **Why now:** Personal workflow; the same four labels exist in every account.
- **Success looks like:** Out of the box the sidebar reads Inbox, Drafts, Outbox, Sent, Messages, Services, Community, Notes, Archive, Junk, Trash. Clicking a label lists the threads that carry it, from every signed-in account, merged newest first.

Terms: a "label folder" is a sidebar item backed by a Gmail user label chosen by name. System folders are the existing `Mailbox` cases.

## 2. Scope
### In scope
- Label folders in the sidebar between Sent and Archive, in the user's chosen order, each with a line-art SF Symbol.
- Default pinned set: Messages, Services, Community, Notes, with fitting icons; any other label uses a generic tag icon.
- A Settings section (General) that lists the user labels found across the signed-in accounts and lets the user pin/unpin and reorder them.
- Matching a pinned name to each account's label ID; accounts without that label are skipped.
- Listing, caching, paging, refresh, search-within-folder and the Mailbox menu (with ⌘1…⌘9 in sidebar order) for label folders.

### Non-goals (explicitly NOT doing)
- Applying, removing, creating, renaming or deleting labels from Postie.
- Unread-count badges on label folders.
- Nested-label trees, label colours, or Gmail system labels (Starred, Important, Chats, Categories) as folders.
- Per-account sidebars; the merged all-accounts view stays.
- Changing how Inbox, Archive and the other system folders are queried.

## 3. Acceptance criteria

**F02-AC1: Default sidebar**
- GIVEN no stored pin list
- WHEN the main window shows
- THEN the sidebar order is Inbox, Drafts, Outbox, Sent, Messages, Services, Community, Notes, Archive, Junk, Trash, and the four label folders show distinct line-art icons (outline symbols, not filled)

**F02-AC2: Open a label folder**
- GIVEN two accounts that both have a label named "Services" with threads on it
- WHEN the user selects "Services"
- THEN the list shows exactly the threads carrying that label in either account, merged newest first, and the header title is "Services"

**F02-AC3: Account without the label (edge case)**
- GIVEN account A has "Notes" and account B does not
- WHEN the user selects "Notes"
- THEN A's labelled threads show, B is skipped with no error banner, and a refresh does not retry B in a loop

**F02-AC4: Choose and order labels**
- GIVEN the accounts have user labels including ones outside the default four
- WHEN the user opens Settings, pins "Receipts", unpins "Community" and moves "Notes" above "Messages"
- THEN the sidebar updates without a restart to the new set and order, the choice survives relaunch, and system labels never appear in the picker

**F02-AC5: Membership stays correct after sync**
- GIVEN a label folder is cached and open
- WHEN Gmail history reports a thread gaining or losing that label
- THEN after the refresh the thread appears or disappears in that folder, and other folders are unaffected

**F02-AC6: Search is scoped**
- GIVEN a label folder is open
- WHEN the user searches for a term
- THEN only threads with that label that match are listed; clearing the search returns the folder list

**F02-AC7: Shortcuts follow the sidebar**
- GIVEN the default sidebar
- WHEN the user opens the Mailbox menu
- THEN ⌘1…⌘9 map to the first nine items in sidebar order (⌘5 Messages … ⌘8 Notes, ⌘9 Archive); Junk and Trash have none

**F02-AC8: Selected label disappears (edge case)**
- GIVEN a label folder is selected
- WHEN it is unpinned in Settings, or no signed-in account has it any more
- THEN the window falls back to Inbox and shows no error

## 4. Approach (fit with the existing code)
- **Design:** `Mailbox` (`Postie/Models/MailModels.swift:3`) is a closed `CaseIterable` enum persisted by `rawValue` and switched on in `GmailAPI.threads(in:)` (`Postie/Gmail/GmailAPI.swift:171`), `GmailConversation.belongs(to:)` (`Postie/Gmail/GmailSync.swift:242`), `GmailCache` (`mailbox TEXT` columns) and `MailCommands`. Add a label case carrying the label name, with a stable string key (for example `label:Services`) used for the cache. The sidebar and menu iterate an ordered folder list (system folders plus pinned labels) instead of `Mailbox.allCases`.
- **Label IDs:** user labels have per-account IDs (`Label_123`), so resolve name to ID per account with Gmail `labels.list` (new endpoint on `GmailAPI`, beside `labels/INBOX` at ~line 223, plus a `FixtureTransport` case). Query threads with `labelIds=<id>`. `belongs(to:)` needs the account's label ID, so membership for incremental sync is computed with that account's name-to-ID map.
- **Pins:** `SettingsKey.pinnedLabels` (ordered `[String]`, default the four names) in UserDefaults, modelled on the existing `SettingsKey` keys in `Postie/Views/SettingsView.swift`; picker in `GeneralSettings`.
- **Impacted code:** `Postie/Models/MailModels.swift`, `Postie/Gmail/GmailAPI.swift`, `Postie/Gmail/GmailSync.swift`, `Postie/Gmail/GmailCache.swift`, `Postie/Gmail/MailHub.swift` (merge, fallback to Inbox), `Postie/Gmail/GmailReaderStore.swift`, `Postie/Views/MailComponents.swift` (`MailboxSidebar`), `Postie/Views/MailCommands.swift`, `Postie/Views/SettingsView.swift`, `Postie/Models/SelectionRegressionMail.swift` (fixture), `Postie/Localizable.xcstrings`.
- **Data / contracts:** no schema change expected (folder keys are strings); one new UserDefaults key; one new read-only Gmail call (`labels.list`, covered by existing mail scope).
- **Dependencies:** none.
- **Alternatives considered:** Gmail search `q=label:Name` (no ID lookup) rejected: it matches nested labels and cannot back `belongs(to:)`. Fixed four labels rejected by Adam in favour of a picker.

## 5. Norms and safeguards
- **Conventions:** `String(localized:)` for UI text, `Log` categories with no content, addresses or tokens (CLAUDE.md); typed errors; copy the nearest existing folder code.
- **Security / privacy:** label names are user data; never log them.
- **Performance budget:** one `labels.list` per account per session (cached in memory); label folders add no work for accounts when not opened.
- **Upstream fit:** fork-only; keep the diff small.

## 6. Verification matrix

| AC | Verification | Test / check | Runs in |
|---|---|---|---|
| F02-AC1 | Unit test + manual | folder-list order and symbols (`SidebarFoldersTests`); look at icons | phase gate, ship |
| F02-AC2 | Unit test | merged two-account label listing (`GmailLabelFolderTests`, `FixtureTransport`) | phase gate |
| F02-AC3 | Unit test | missing-label account skipped | phase gate |
| F02-AC4 | Unit test + manual | pin store order and persistence; Settings UI by hand | phase gate, ship |
| F02-AC5 | Unit test | history fixture adds/removes the label | phase gate |
| F02-AC6 | Unit test | search query includes the label ID | phase gate |
| F02-AC7 | Unit test | shortcut mapping helper | phase gate |
| F02-AC8 | Unit test | hub falls back to Inbox | phase gate |

Tests use `FixtureTransport`, `GmailCache.inMemory()`, `MemoryAccountVault`; no network or Keychain.

## 7. Open questions
- [ ] Icon choices: Messages `bubble.left.and.bubble.right`, Services `wrench.and.screwdriver`, Community `person.2`, Notes `note.text`, other labels `tag`. Confirm the symbols exist on macOS 26 and that you like them (Adam, before build).
- [ ] How does the closed `Mailbox` enum take a label case without breaking `CaseIterable`, the cache's `Mailbox(rawValue:)` loads and the exhaustive switches? Needs a design pass in phase 1 (critique).
- [ ] Settings picker while offline or signed out: show the last known labels (cache) or only pinned names? Guess: pinned names plus any labels found this session.
- [ ] Gmail label names are unique per account but may differ in case across accounts: match case-insensitively? Guess: yes.
- [ ] Renumbering shortcuts removes ⌘ shortcuts from Junk and Trash (Adam chose sidebar order). Acceptable?

## 8. Decision log
- 2026-12-08 v0.1: initial draft. Interview: label source = picker from account labels (not fixed four); missing label = skip account; no unread badges; shortcuts renumbered to sidebar order.
