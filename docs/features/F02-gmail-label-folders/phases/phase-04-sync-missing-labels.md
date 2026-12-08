# F02 Phase 04: Sync with missing and deleted labels

- **Status:** DONE
- **Spec:** docs/features/F02-gmail-label-folders/spec.md (v0.4)
- **Covers:** F02-AC3b, F02-AC8b

## Objective
Make the sync loop terminate for a label an account lacks, and make a deleted label unable to break Inbox sync, including on a rebuild.

## Prerequisites
- Phase 03 DONE (gates green).
- `GmailSyncBatch.labelMap` and the snapshot-exempt purge exist.

## Scope
### In scope
- An unresolved requested label folder is re-snapshotted as an empty `GmailPage` on every `perform` (no request), so `synchronize` ends and the folder shows empty.
- `rebuild` snapshots cached label folders but drops any label folder the final map does not contain (except the requested one), so it is purged. No pinned filter: unpinning cancels sync and purges first (phase 06).
- A label deleted mid-session with a stale map: at most one failed `threads` request and one `labels.list` reload (phase 02), then it counts as missing and is purged.

### NOT in scope (do not implement)
- Hub, sidebar, placeholder text, pins, unpin purge hook (later phases).

## Acceptance criteria
- [x] **F02-AC3b** GIVEN the requested label is not in the account's labels WHEN `synchronize` runs twice THEN both calls finish, an empty `folderState` row exists after each, no error is thrown, and the label rows are not purged → `GmailSyncTests/unresolvedRequestedLabelFinishesTwice`
- [x] **F02-AC8b** GIVEN a cached label folder whose label was deleted WHEN history expires and the account rebuilds THEN Inbox and the other folders still sync, and the label's rows are removed → `GmailSyncTests/rebuildSurvivesDeletedLabel`
- [x] **F02-AC8b** GIVEN a stale map after a mid-session deletion WHEN the account syncs THEN there is at most one failed `threads` request and one `labels.list` reload, then the label is purged → `GmailSyncTests/midSessionDeletedLabelIsPurged`
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Gmail/GmailSync.swift` — `perform` and `rebuild` label handling, `synchronize` termination (exists: yes)
- `Tests/GmailSyncTests.swift` — the three tests (exists: yes)

## Technical notes
- Termination bug to guard: on the second refresh the requested label's row already exists, so `needsSnapshot` is false; with no snapshot in the batch the phase 03 purge rule would delete the row and `synchronize` (`GmailSync.swift:94`) would spin calling `history`. The coordinator must decide "unresolved" (read the map at the start of `perform` for a requested label) and snapshot it anyway.
- `rebuild` (`GmailSync.swift:157`) currently snapshots every cached folder: a failing `threads` for one stale label must not throw the whole account's rebuild.
- Verify the "no `threads` request" claim for the coordinator level through `SyncTestAPI.mailboxCalls` and the API level through `FixtureTransport.requests` (phase 02).

## Manual checks
1. None (no UI yet).

## Notes (written during the build)
- `midSessionDeletedLabelIsPurged` passed before any production change (phase 03's purge already covers it); the API-level "one failed threads request, one reload" is `GmailLabelAPITests` (phase 02).
- `GmailSyncCoordinator.isUnresolvedLabel` reads the map once per `perform` for a requested label; a failed list returns false so the normal request surfaces the error.
- `rebuild` drops non-requested label snapshots absent from the final map, so `applySync` purges them.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
