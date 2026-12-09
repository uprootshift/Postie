# F03 Phase 02: Which threads can move and which rows the popup offers

- **Status:** DONE
- **Spec:** docs/features/F03-move-to-label/spec.md (v0.5)
- **Covers:** F03-AC1a, F03-AC4, F03-AC5a

## Objective
Decide, before any UI exists, whether `v` applies and which of Inbox and the sort labels to list for a selection.

## Prerequisites
- Phase 01 DONE (gates green).
- `GmailLabelListing.labelIDs()` exists (F02).

## Scope
### In scope
- `GmailReaderStore.labelIDs() async -> [String: String]?` (cast `api as? any GmailLabelListing`, like `userLabelNames()`); `nil` when the API cannot list or the call fails.
- `MailHub.canMove(_ key:)` modelled on `canTrash` (`MailHub.swift:669`): false for local drafts, Outbox, Drafts, Trash, Junk, search results carrying TRASH or SPAM, and threads with nothing to change (outside Sent: no received message; in Sent: no sent message).
- A pure `MoveToLabelOptions` type (new, `Models/MoveToLabelOptions.swift`): given the open folder, `searchScope`, the pinned names, and each movable thread's account label map, returns the rows in order Inbox, Messages, Services, Community, Notes with their letters. Inbox hidden when the open folder is Inbox; a sort label hidden when unpinned, missing from any movable thread's account, or the open folder (own-folder rule only when `searchScope == .folder`). Unloadable account labels count as unavailable.
- `MailHub` entry that resolves labels per account for the movable keys and returns the rows, or nothing when no row qualifies. Selected keys are captured by the caller; a stale result is discarded (use `Generation`).

### NOT in scope (do not implement)
- The popover view, key handling, and any Gmail write (phases 03 and 04).

## Acceptance criteria
- [x] **F03-AC1a** GIVEN a thread selected in Sent and all four labels pinned and present WHEN rows are computed THEN they are Inbox, Messages, Services, Community, Notes with letters i, m, s, c, n → `MoveToLabelTests/optionsListed`
- [x] **F03-AC4** GIVEN one label unpinned, another missing from one selected thread's account, and the open folder a third sort label WHEN rows are computed THEN only Inbox and the remaining available label are listed, and the omitted letters are not rows → `MoveToLabelTests/unavailableAndOwnFolderOmitted`
- [x] **F03-AC5a** GIVEN no selection, Outbox, Drafts, Trash, Junk, a search result with TRASH or SPAM, a local draft, or no row qualifying WHEN `canMove` or the rows are computed THEN `v` does not apply → `MoveToLabelTests/canMoveRules`
- [x] **F03-AC4** (scope) GIVEN a search with `searchScope == .allMail` WHEN rows are computed THEN every row shows, including the open folder's → `MoveToLabelTests/allMailSearchShowsEveryRow`
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Models/MoveToLabelOptions.swift` — row logic (exists: no (new))
- `Postie/Gmail/GmailReaderStore.swift` — `labelIDs()` near `userLabelNames()` (exists: yes)
- `Postie/Gmail/MailHub.swift` — `canMove`, rows entry (exists: yes)
- `Tests/MoveToLabelTests.swift` — tests above (exists: yes, from phase 01)
- `Tests/MailHubTests.swift` — hub-level case with two `HubAPI`s having different label maps (exists: yes)

## Technical notes
- `GmailAPI.labelIDs()` keys are lowercased full names and hold user labels only; look up `name.lowercased()`. INBOX and UNREAD are system IDs used literally.
- Sort-label names come from `PinnedLabels.defaultNames` (as a separate constant, see spec §1); pinned state comes from `PinnedLabels` read from `UserDefaults` (`SettingsKey.pinnedLabels`).
- Pass the pinned list into the pure type so tests need no `UserDefaults`.
- Fakes: extend `ControlledRemovalAPI` with an injected label map (spec §4) or reuse `HubAPI` in `MailHubTests.swift`.

## Manual checks
1. None (no UI yet).

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->
- Test target failed to build with `@MainActor` on the `MoveToLabelTests` suite (`'nonisolated'` error reported at `GmailTestSupport.swift:41`; bisected to eb4ecb9). The suite is now non-isolated; tests that touch the hub carry `@MainActor` per function. All phase 02 tests are in `extension MoveToLabelTests`.
- `HubAPI` (MailHubTests.swift) now conforms to `GmailLabelListing` (default map = the label folders it serves) and takes `folders:` and `labelMap:`.
- `MailHub.moveOptions(for:)` discards a result if the folder or `searchGeneration` changed while labels loaded; no test for that path yet. Phase 04 should re-check selection before opening the popover.
- Phase 03 can use `movesFromSent` (private in MailHub) for the fromSent flag.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
