# F02 Phase 06: Pin logic and purge on unpin

- **Status:** DONE
- **Spec:** docs/features/F02-gmail-label-folders/spec.md (v0.4)
- **Covers:** F02-AC4a, F02-AC7

## Objective
Add the single writer for pins, the picker's label source, and the purge-and-fallback behaviour when a label is unpinned.

## Prerequisites
- Phase 05 DONE (gates green).
- `PinnedLabels` and the sidebar exist.

## Scope
### In scope
- `PinnedLabels` operations: pin, unpin, move; de-duplication case-insensitively (the stored string is kept exactly).
- `MailHub.availableLabels`: user labels merged across accounts, de-duplicated case-insensitively, plus the pinned names and any found this session; never system labels; nested labels with full path.
- `MailHub.setPinnedLabels(_:)`, the only writer: cancel each reader's sync (new `GmailReaderStore` method, since `synchronizer` is private), purge removed keys for every session (new `GmailCacheSession.purge(mailbox:)`), fall back to Inbox if the selected label was removed, then write the value.

### NOT in scope (do not implement)
- The Settings picker UI and the live sidebar check (phase 07).
- Anything that changes Gmail: unpinning touches the local cache only.

## Acceptance criteria
- [x] **F02-AC4a** GIVEN a pinned list WHEN a label is pinned, one unpinned and "Notes" moved above "Messages" THEN the list reflects exactly that order, duplicates that differ only by case are rejected, and encode then decode keeps the order → `PinnedLabelsTests/pinUnpinAndMove`
- [x] **F02-AC4a** GIVEN two accounts with user labels (including "Projects/Notes") and system labels WHEN `hub.availableLabels` is read THEN it lists the merged, de-duplicated user labels with full paths plus the pinned names, and no system labels → `MailHubTests/availableLabelsMergeAccountsAndExcludeSystem`
- [x] **F02-AC7** GIVEN a cached label folder with threads WHEN it is unpinned THEN the sync is cancelled first, its `folderState` and `folderEntries` rows are gone for every account, and no mutating Gmail call is made → `MailHubTests/unpinCancelsSyncThenPurges`
- [x] **F02-AC7** GIVEN the selected folder is that label WHEN it is unpinned THEN `hub.mailbox == .inbox` and `mailboxError` is nil → `MailHubTests/unpinSelectedLabelFallsBackToInbox`
- [x] `GmailCacheSession.purge(mailbox:)` removes only that key's rows → `GmailCacheTests/purgeRemovesOnlyThatFolder`
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Models/PinnedLabels.swift` — operations (exists: yes, from phase 05)
- `Postie/Gmail/MailHub.swift` — `availableLabels`, `setPinnedLabels` (exists: yes)
- `Postie/Gmail/GmailReaderStore.swift` — method that cancels the synchronizer, near `reset()` ~line 98 (exists: yes)
- `Postie/Gmail/GmailCache.swift` — `GmailCacheSession.purge(mailbox:)` and its actor method (exists: yes)
- `Tests/PinnedLabelsTests.swift`, `Tests/MailHubTests.swift`, `Tests/GmailCacheTests.swift` — the tests above (exists: yes)

## Technical notes
- `MailHub.swift` is fragile (928 lines, many revision counters): add the two members in the existing section style and do not touch search, removal or outbox code.
- `GmailReaderStore.reset()` already calls `synchronizer?.cancel()` (line 99): copy that for the new cancel method, without the rest of `reset()`.
- `GmailCacheSession` forwards to the `GmailCache` actor (see `GmailCache.swift:33-37`): follow that shape; use a transaction and delete both tables' rows.
- Cancel then purge in that order; the checkpoint is unaffected, so a half-finished batch could otherwise recreate the folder (spec §4).

## Manual checks
1. None (logic only; the UI check is phase 07).

## Notes (written during the build)
- Phase 07 must call `await hub.loadAvailableLabels()` before showing the picker; `hub.availableLabels` is pinned names plus labels found by that call. It is not live.
- `MailHub.init` gained `defaults: UserDefaults = .standard`; `hub.pinnedLabels` reads `SettingsKey.pinnedLabels` from it. The Settings UI must write only via `setPinnedLabels(_:)`.
- Extra reader methods: `cancelSync()`, `purgeCachedFolder(_:)`, `userLabelNames()`.
- Tests don't observe cancel-before-purge directly (order is by code). Optional later test.
- Two earlier full runs showed Outbox/DraftRecovery/`MailHubTests/sending` failures; two later full runs showed only the baseline `insertedNotification` failure. Cause of the transient failures not found.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
