# F02 Phase 05: Sidebar label folders, pins and opening a label

- **Status:** DONE
- **Spec:** docs/features/F02-gmail-label-folders/spec.md (v0.4)
- **Covers:** F02-AC1b, F02-AC2, F02-AC3c

## Objective
Show the pinned label folders after Trash (default four), open one across accounts, and give an empty label folder its message, completing the walking skeleton.

## Prerequisites
- Phase 04 DONE (gates green).
- Label listing and sync work against `SyncTestAPI` (phases 02-04).

## Scope
### In scope
- `PinnedLabels` (`RawRepresentable<String>`, JSON `[String]`, default Messages, Services, Community, Notes; malformed input gives the default) and `SettingsKey.pinnedLabels`.
- `MailboxSidebar` and the Mailbox menu iterate `Mailbox.system` plus the pinned labels (read via `@AppStorage` inside `MailboxSidebar` and in `MailCommands`). ⌘1-⌘7 unchanged; Messages ⌘8, Services ⌘9, the rest none.
- Opening a label folder lists merged threads from every account, newest first, title = the full label path.
- Empty label folder: title "No conversations labelled <title>" with the label icon.

### NOT in scope (do not implement)
- Settings picker, `setPinnedLabels`, purge on unpin, Inbox fallback (phase 06 and 07).
- Archive stays Inbox-only (`canArchive`, `GmailReaderStore.swift:257`); do not change it.

## Acceptance criteria
- [x] **F02-AC1b** GIVEN no stored pins WHEN the folder list is built THEN the order is Inbox, Drafts, Outbox, Sent, Archive, Junk, Trash, Messages, Services, Community, Notes; shortcut indices 0-6 are unchanged, Messages is ⌘8, Services ⌘9, Community and Notes have none → `MailboxFoldersTests/defaultOrderAndShortcuts`
- [x] **F02-AC1b** GIVEN no stored value, malformed text, or a stored list WHEN `PinnedLabels` is decoded THEN it yields the default, the default, or that list in order; encode then decode round-trips → `PinnedLabelsTests/defaultMalformedAndRoundTrip`
- [x] **F02-AC2** GIVEN two `HubAPI` accounts that both have "Services" threads WHEN `hub.changeMailbox(.label("Services"))` and refresh THEN `hub.conversations` is exactly those threads from both accounts, newest first, and `hub.mailbox.title == "Services"` → `MailHubTests/labelFolderMergesAccountsNewestFirst`
- [x] **F02-AC3c** GIVEN no account has the label WHEN the folder is shown THEN the empty-state title is "No conversations labelled <title>" with the label's symbol → `ListPlaceholderTests/labelFolderEmptyState`
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Models/PinnedLabels.swift` — value type (exists: no (new))
- `Postie/Views/SettingsView.swift` — `SettingsKey.pinnedLabels` only, line 3 (exists: yes)
- `Postie/Views/MailComponents.swift` — `MailboxSidebar` reads pins, lists system + labels (exists: yes)
- `Postie/Views/MailCommands.swift` — menu list; make `shortcut(forMailboxAt:)` internal for the test, ~line 33 (exists: yes)
- `Postie/Views/ConversationListView.swift` — label empty state, ~line 205-225; extract the title into a small testable helper (exists: yes)
- `Tests/MailHubTests.swift` — `HubAPI` can serve label mail; merge test (exists: yes)
- `Tests/MailboxFoldersTests.swift`, `Tests/PinnedLabelsTests.swift`, `Tests/ListPlaceholderTests.swift` — new (exists: no (new))

## Technical notes
- This phase is at the top of the size budget: if it passes ~300 changed lines, split the empty-state helper into its own commit and tell the user.
- `@AppStorage` cannot store `[String]`: `PinnedLabels` is `RawRepresentable<String>` (copy the plain-key pattern of `SettingsKey` in `SettingsView.swift:3`). Tests cover encode/decode, not `UserDefaults.standard`.
- `HubAPI` is an actor in `MailHubTests.swift:5`, used by other suites (`OptimisticRemovalTests`, `InboxBulkSelectionTests`): extend it compatibly (labelled mail is opt-in), and it needs a `GmailLabelListing` conformance in the test for the merge only if the hub path calls it.
- Hub path: `MailHub.changeMailbox` already passes the folder to every reader; label folders need no hub change here.
- Never log label names.

## Manual checks
1. Launch with `-PostieSelectionRegression`, system Dark or Light: sidebar shows the 11 items in the order above (label folders will be empty there). Selecting a label shows the empty state.

## Notes (written during the build)
- AC2 passed on the first run: the hub already merges per-account folders, so only the `HubAPI` test double changed (opt-in `labelled`).
- `MailCommands.shortcut(forMailboxAt:)` is `nonisolated static`. Plain internal made the test target fail with a bogus `'nonisolated'` error in `Tests/GmailTestSupport.swift` (compiler quirk, depends on file batching). New `@MainActor` test suites avoid a similar error.
- Helpers: `Mailbox.folders(pinned:)` and `PinnedLabels.mailboxes` in `PinnedLabels.swift`; `ListPlaceholder.labelEmptyState(for:)` (now internal).
- Manual check (sidebar order, empty state under `-PostieSelectionRegression`) not yet confirmed by Adam.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
