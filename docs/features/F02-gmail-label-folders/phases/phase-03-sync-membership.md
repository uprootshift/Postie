# F02 Phase 03: Sync membership: label folders stay correct

- **Status:** DONE
- **Spec:** docs/features/F02-gmail-label-folders/spec.md (v0.4)
- **Covers:** F02-AC5, F02-AC9

## Objective
Make incremental sync keep label folders correct by carrying the account's label map into `applySync`, including the first sync after a relaunch.

## Prerequisites
- Phase 02 DONE (gates green).
- `GmailLabelListing.labelIDs()` exists.

## Scope
### In scope
- `GmailSyncBatch.labelMap: [String: String]`; `belongs(to:labelMap:)` (renamed from `belongs(to:)`): `.label(name)` is a member when `labelMap[name.lowercased()]` is in the thread's `labelIDs` AND `labelIDs` is disjoint from SPAM/TRASH.
- The coordinator casts `api as? any GmailLabelListing` (as `GmailReaderStore.init` does for `GmailSearching`); non-conformers give an empty map. It reads `labelIDs()` AFTER taking the snapshots, whenever `cache.cachedMailboxes()` has a label folder or the requested folder is one.
- If `labelIDs()` throws, the sync fails with that error: no batch, no purge.
- `applySync`: a `.label` folder missing from `labelMap` AND not in `batch.snapshots` is purged (`folderState` and `folderEntries` rows deleted in the same write); a folder snapshotted in this batch keeps its row, even when empty.

### NOT in scope (do not implement)
- Requested-but-unresolved label snapshotting, `rebuild` handling of deleted labels, mid-session deletion (phase 04).
- Hub, sidebar, pins, unpin purge (later phases). Do not add the `purge(mailbox:)` hook yet.

## Acceptance criteria
- [x] **F02-AC5** GIVEN cached Inbox and "Notes" WHEN history reports a thread gaining, then another losing the Notes label THEN after the sync the first appears in Notes and the second is gone, and Inbox is unchanged → `GmailSyncTests/labelGainAndLossUpdatesFolder`
- [x] **F02-AC5** GIVEN a thread with the Notes label that is also TRASH WHEN synced THEN it is not in Notes → `GmailSyncTests/trashedLabelledThreadStaysOutOfFolder`
- [x] **F02-AC9** GIVEN Inbox and "Notes" cached and no map loaded yet WHEN an Inbox incremental sync changes a thread that carries Notes THEN the thread is still in Notes → `GmailSyncTests/relaunchSyncKeepsLabelFolderThreads`
- [x] (spec §4) GIVEN a label folder missing from the map and not snapshotted WHEN `applySync` runs THEN its rows are purged; a folder in `batch.snapshots` keeps its (even empty) row → `GmailCacheTests/missingLabelFolderIsPurgedUnlessSnapshotted`
- [x] (spec §4) GIVEN `labelIDs()` throws WHEN the sync runs THEN the sync fails and every cached label row still exists → `GmailSyncTests/failedLabelListKeepsRows`
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Gmail/GmailSync.swift` — batch field, `belongs(to:labelMap:)`, coordinator reads the map (exists: yes)
- `Postie/Gmail/GmailCache.swift` — `applySync` membership and purge, lines ~355-375 (exists: yes)
- `Tests/GmailSyncTests.swift` — `SyncTestAPI` conforms to `GmailLabelListing` (script `labelIDs` results); new tests (exists: yes)
- `Tests/GmailCacheTests.swift` — purge-rule test with `GmailCache.inMemory()` (exists: yes)

## Technical notes
- `applySync` evaluates membership for EVERY cached folder, not just the open one (`GmailCache.swift:355`): an empty map would silently empty cached label folders. That is the AC9 failure; the test must run an Inbox sync with a label folder cached.
- `folders` is read from `folderState` after the snapshot rows are written: the snapshot exemption is what stops the purge from deleting a row written in the same batch.
- Only call sites of `belongs(to:)`: `GmailCache.swift:361,371`.
- `SyncTestAPI` is `private` in `GmailSyncTests.swift:377`; the cache-level test builds its batch directly.

## Manual checks
1. None (no UI yet).

## Notes (written during the build)
- `applySync` also evaluates membership while seeding: tests that seed a label folder via `applySync` must pass `labelMap` (the test `seed` helper now takes one), or the rows are emptied.
- `trashedLabelledThreadStaysOutOfFolder` passed before the production change (no label was a member at all); it is now a real guard on the SPAM/TRASH rule.
- Use the class form for Test (one) (`-only-testing:PostieTests/GmailSyncTests`); a method name without `()` matched zero tests and reported success.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
