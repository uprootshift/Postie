# Critique: F02 Gmail label folders in the sidebar (spec v0.3) — Round 3 — 2026-12-08

**Score:** NOT READY
**Summary:** v0.3 fixes every round-2 blocker in substance. The map now lives in `GmailAPI`, the batch carries the full map, unresolved requested labels get an empty snapshot, SPAM/TRASH are excluded, and `setPinnedLabels` cancels sync before it purges. One blocker is left, and the spec introduced it itself. Two of its own rules conflict: "purge unresolved label folders in `applySync`" and "snapshot the requested unresolved label as empty so `synchronize` ends". In `GmailCache.applySync`, `folders` is read from `folderState` *after* the snapshot rows are written (`GmailCache.swift:355`). So a literal build purges the row it just wrote, and AC3 loops forever again. The fix is one sentence. The remaining items are plumbing details that the builder would otherwise have to guess.

### Round 2 issues resolved in v0.3
- The map moved into `GmailAPI`. `threads` short-circuits unresolved labels for both listing and search (§4 "Label IDs").
- The coordinator loads the full map when label folders are cached. `applySync` purges instead of recomputing. Relaunch case is AC9.
- The requested unresolved label writes an empty snapshot. This is resolved in intent, but it now conflicts with the purge rule (see 🔴 below).
- `belongs(to: .label)` excludes SPAM/TRASH, and the AC5 fixture covers a trashed thread.
- `MailHub.setPinnedLabels` is the only writer, `hub` is passed to `GeneralSettings`, and the coordinator receives the pinned set. The last of these is underspecified (see 🟡).
- AC7: sync is cancelled before the purge.
- AC8: reload once on a 400/404. Partly resolved, because the ordering against the batch map is not stated (see 🟡).
- §6 names `HubAPI` and `SyncTestAPI`.
- AC3 empty-state text is defined, and `ConversationListView.swift` is in Impacted code.
- Nits fixed: `MailCommands` added as a reader, case de-duplication, `rebuild` line 157, archive non-goal. Q1 stays open on purpose until the manual check.

## Issues
- 🔴 [§4 "Into sync" vs "Missing and stale labels", AC3] **The purge rule deletes the empty snapshot that is meant to end `synchronize`.** In the same batch, the requested label is unresolved, so it is missing from `batch.labelIDs`, and it is also in `batch.snapshots` as an empty page. `applySync` writes the snapshot's `folderState` row first (`GmailCache.swift:343–354`), then reads `folders` from `folderState` (line 355), which is where a builder will put "purge unresolved". The row is deleted in the same write, `cache.loadMailbox` returns nil, and `synchronize` (`GmailSync.swift:116`) repeats `perform` forever. Each pass calls `history`, so it hits the network in a tight loop. This is the round-2 bug back again. → Change §4 "Into sync" to: "In `applySync`, a `.label` folder that is missing from `batch.labelIDs` **and not in `batch.snapshots`** is purged (rows deleted in the same write). A folder snapshotted in this batch keeps its row, even when empty." Also add to "Missing and stale labels": "An unresolved requested label is re-snapshotted as empty on every `perform` (it is free: no request), so it is never purged while open." Extend the AC3 test so that it calls `refresh()` twice, and assert that it finishes both times.
- 🟡 [§4 Label IDs, AC8 mid-session] **The order of map read, snapshots and the 400/404 reload is not stated, and AC8's THEN is not true for the mid-session case.** Take a map loaded earlier in the session that still holds the deleted label's ID. Then `rebuild` *does* send `threads?labelIds=<dead id>` (contrary to "no `threads` request"). `GmailAPI` reloads the map and returns an empty page. But if the coordinator read `api.labelIDs()` before snapshotting, the batch still has the label as resolved, so its rows are emptied, not removed. → State: "The coordinator reads `api.labelIDs()` for the batch **after** taking the snapshots, so a reload during snapshotting is reflected. A label that the reload found missing is dropped from `batch.snapshots`, so it is purged." Reword AC8: "the stale label is skipped (no `threads` request when the map is already current; at most one failed request plus one `labels.list` reload when it is not) and its cache rows are removed."
- 🟡 [§4 Into sync] **What happens when `labels.list` fails is not specified.** The coordinator now calls `api.labelIDs()` before *every* batch whenever a label folder is cached. If that call throws (offline, 5xx, 429), the builder has two choices. Propagating the error means label support can fail an Inbox sync. Swallowing it and using an empty map purges every cached label folder, which is the round-2 bug again. → Add: "If `labelIDs()` throws, the sync fails with that error like any other request (no batch, no purge). An empty map is used only when the API does not conform to `GmailLabelListing`." Add one `SyncTestAPI` case: `labelIDs()` throws, then the label rows still exist and Inbox shows the error state, as for other request failures.
- 🟡 [§4 Into sync, §6] **The coordinator's `api` is `any GmailSyncReading` (`GmailSync.swift:78`), which has no `labelIDs()`.** Also, `belongs(to:labelIDs:)` reuses the name `labelIDs`, which `GmailConversation` already uses for its own label set. So "member when `labelIDs.contains(id)`" can be read two ways. → Say: "The coordinator casts `api as? any GmailLabelListing` (like `GmailReaderStore.init` does for `GmailSearching`). Non-conformers get an empty map. `SyncTestAPI` conforms." Rename the parameter to `belongs(to:labelMap:)`, with the rule: "`.label(name)`: `labelMap[name.lowercased()].map { labelIDs.contains($0) } ?? false`, and `labelIDs` is disjoint from SPAM/TRASH."
- 🟡 [§4 Pins] **"The pinned set is passed to `synchronize` by the reader" has no source and ripples through 16 call sites.** `GmailReaderStore` has no access to pins, and `synchronize(mailbox:)` is called 16 times across `Postie` and `Tests`. The "not pinned" filter in `rebuild` is also redundant: `setPinnedLabels` cancels sync and then purges, so an unpinned folder is no longer in `cachedMailboxes()` when the next sync starts. → Simplest: drop "or not pinned" from §4 "Missing and stale labels" and drop the pinned parameter. Rely on the cancel-then-purge in `setPinnedLabels`. If you keep it, state where the reader gets the set (for example, a `pinnedLabels` property that `MailHub` sets at session creation and in `setPinnedLabels`) and give the parameter a default so the existing call sites don't change.
- 🟢 [§4 Impacted code] The sidebar's parent is `GmailInboxView.swift:48` (`MailboxSidebar(selection:badges:)`), and it is not listed. `SettingsView.swift:172` (the `#Preview` `GeneralSettings()`) also needs a hub. → Add `GmailInboxView.swift`, or have `MailboxSidebar` read `@AppStorage` itself (smaller diff, matching `ConversationListView.swift:6`). Mention the preview.
- 🟢 [§4 Pins] `setPinnedLabels` needs two small hooks that don't exist yet. `GmailReaderStore.synchronizer` is private, so the reader needs a method that cancels it, and `GmailCacheSession` needs a `purge(mailbox:)` method. → Name both, so the builder doesn't reach into private state.

## Questions for the author
- Are you OK with dropping the "not pinned" filter from `rebuild` and relying on cancel-then-purge? It removes the pinned-set plumbing through the reader and coordinator.

## Revision checklist
- [ ] §4: exempt folders in `batch.snapshots` from the purge; re-snapshot the requested unresolved label on every `perform`; AC3 test refreshes twice
- [ ] §4/AC8: read the batch map after the snapshots; drop labels the reload found missing; reword AC8's "no `threads` request"
- [ ] §4: `labelIDs()` failure fails the sync (no purge); add the test case
- [ ] §4: coordinator casts to `GmailLabelListing`; rename the `belongs` parameter to `labelMap` and spell out the rule
- [ ] §4: drop the "not pinned" `rebuild` filter (or specify the reader's source and a default parameter)
- [ ] Impacted code: `GmailInboxView.swift` or sidebar-local `@AppStorage`; the `SettingsView` preview; name the reader-cancel and cache-purge hooks

---

## Round 2 — 2026-12-08

# Critique: F02 Gmail label folders in the sidebar (spec v0.2) — Round 2 — 2026-12-08

**Score:** NOT READY
**Summary:** v0.2 settles most of round 1. The `Mailbox` shape, batch-carried IDs, pin storage, matching rules, nested labels, the show-always rule, and the new AC7/AC8 are all decided, and the cited call sites check out. What is still missing is the plumbing for the label name-to-ID map. The map is placed in `GmailReaderStore`, but the three places that actually need it can't reach it: `GmailAPI.threads`, the coordinator's `rebuild`, and `applySync` running for folders other than the open one. As written, two failures follow. Cached label folders get silently emptied on the first sync after a relaunch. Opening a label an account lacks spins forever in `synchronize`.

### Round 1 issues resolved in v0.2
- `Mailbox` shape decided, with call sites listed (all verified: `MailComponents.swift:139`, `MailCommands.swift:69`, `GmailCache.swift:325,356`, `Tests/GmailAPITests.swift:23`, `Tests/GmailUnreadCountTests.swift:73`, `Tests/GmailSyncTests.swift:405`).
- Map reaches `belongs` through `GmailSyncBatch.labelIDs`. This is only partly resolved: the ownership and plumbing are still wrong (see 🔴 1 and 🔴 2).
- Missing/stale label rules and AC8 added. `rebuild` filter stated.
- AC1/AC8 show-or-hide reconciled (always shown, empty if absent).
- `GmailLabelListing` as a separate protocol; `fields` and `type == "user"` stated.
- `PinnedLabels` `RawRepresentable<String>` storage and its tests.
- AC3 made observable through `FixtureTransport.requests` and `mailboxError`.
- §5 performance claim corrected. It is still slightly wrong; see 🟡 below.
- Exact, case-insensitive full-name matching; nested labels shown with their full path.
- AC1 icon names and ⌘ numbering made explicit. ⌘8/⌘9 question answered by placing labels after Trash.
- Extra non-goals added; shortcut test merged into AC1.

## Issues
- 🔴 [§4 Who owns the map / Label IDs] **`GmailAPI` cannot turn `.label(name)` into a `labelIds=` value.** `threads(in:matching:pageToken:)` (`GmailAPI.swift:171–186`) builds the query from the `Mailbox` alone. It has three callers, and none of them has access to `GmailReaderStore`'s map:
  1. `GmailReaderStore.loadPage` (`api.mailbox(currentMailbox, …)`, line ~496)
  2. `GmailSyncCoordinator.perform` and `rebuild` (`GmailSync.swift:134,164`). These hold only `api` and `cache`, run `@concurrent` off the main actor, and have no reference back to the reader.
  3. Search (`search(_:in:pageToken:)`)

  There is also a silent failure. If the builder adds `case .label: break`, an unresolved label in **search** sends a query with no `labelIds`, so it searches the whole mailbox. That breaks AC6 for an account without the label.

  → Move the map into the per-account `GmailAPI` actor. Suggested wording: "`GmailAPI` keeps `labelIDs: [String: String]?` (lowercased full name → ID). It is loaded lazily by `labels.list` the first time a `.label` folder is listed or searched, or when `labelIDs()` is called. It is discarded with the API instance on sign-out or reset. `GmailLabelListing` exposes `userLabels() -> [GmailLabel]` (for the picker) and `labelIDs() -> [String: String]` (for the coordinator). In `threads`, a `.label` whose name is not in the map returns an empty `GmailPage` before building any query. This applies to both listing and search." Then drop the `GmailReaderStore` ownership bullet. Fakes that don't conform return empty label folders through their own `mailbox(_:)`.
- 🔴 [§4 Into sync, AC5, §5] **`applySync` evaluates membership for *every* cached folder, not just the open one, so an empty or partial map deletes label-folder rows.** For each affected thread, `GmailCache.swift:370` deletes *all* of that thread's `folderEntries`, then re-inserts one only where `belongs(to:)` is true (lines 371–374). `folders` comes from `folderState` (line 355). So after a relaunch, with label folders cached from last session, an Inbox sync runs with `batch.labelIDs` empty (the map is "filled on first need", and §5 says "no work until a label folder is first opened"). Every thread that changed is then removed from every cached label folder, and the next refresh doesn't bring it back. "A label with no ID is never a member" makes this the default behaviour.

  → State: "Before building any batch, the coordinator loads `api.labelIDs()` if `cache.cachedMailboxes()` contains a `.label` folder or the requested folder is a label. The batch always carries the full map for the account. In `applySync`, a `.label` folder whose name is missing from `batch.labelIDs` is purged (its `folderState` and `folderEntries` rows are deleted inside the same write), not recomputed." Reword §5: "A session's first sync for an account with cached label folders costs one `labels.list`." Add a test: "GIVEN cached Inbox and Notes folders, WHEN an Inbox incremental sync changes a thread carrying Notes, THEN that thread stays in Notes."
- 🔴 [§4 Missing labels, AC3] **The `synchronize` loop never ends for a label the account lacks.** `GmailSyncCoordinator.synchronize` (`GmailSync.swift:94–121`) repeats `perform` until `cache.loadMailbox(mailbox) != nil`. If "returns an empty page without calling `threads`" means the coordinator adds no snapshot (as the `rebuild` rule, "only label folders that are … resolved", suggests), then no `folderState` row is ever written for B. The loop spins, and the AC3 test hits its `.timeLimit`.

  → Say which one applies. Recommended: "For the *requested* folder, an unresolved label is snapshotted as an empty `GmailPage` (no request), which writes an empty `folderState` row so `loadMailbox` returns an empty folder. Only *other* cached label folders that are unresolved are skipped (and purged per the rule above)."
- 🟡 [§4 Into sync, AC5] `belongs(to: .label)` doesn't say whether Spam and Trash are excluded. `threads.list?labelIds=Label_x` without `includeSpamTrash` leaves out trashed and spammed threads, and trash is allowed in label folders (`canArchive` is Inbox-only, `GmailReaderStore.swift:257`; trash isn't). So a thread trashed from "Services" would come back into the folder on the next history sync if membership only checks the label ID. → "`.label(name)`: `labelIDs.contains(id) && labelIDs.isDisjoint(with: ["SPAM", "TRASH"])`." Add that case to the AC5 fixture.
- 🟡 [§4 Pins, AC7] Nothing says what triggers the purge on unpin. Pins live in `@AppStorage`, which is written by `GeneralSettings`, and `GeneralSettings` has no hub today (`SettingsView.swift:18` calls `GeneralSettings()`). The coordinator, which applies "pinned" in `rebuild`, can't read `@AppStorage` either. → "`MailHub.setPinnedLabels(_:)` is the only writer. It writes `UserDefaults`, purges the removed keys for every session, and falls back to Inbox. `SettingsView` passes `hub` into `GeneralSettings`. `rebuild` gets the pinned set as a parameter from the reader (`synchronize(mailbox:pinned:)`), not from `UserDefaults`."
- 🟡 [§4 Missing and stale labels, AC8] A purge can race an in-flight batch. A batch already holding a snapshot for the label passes `checkCheckpoint` (the purge doesn't change `historyID`), so it recreates `folderState` after the purge. → "Unpin cancels each reader's sync (`GmailSyncCoordinator.cancel()`) before purging." Add a line on this to the AC7 test.
- 🟡 [§5 Performance, AC8] "One `labels.list` per account per session" means a label deleted mid-session leaves its ID in the map. `threads?labelIds=<dead id>` then fails, and the account's `rebuild` throws until the app is relaunched. That is the exact failure AC8 exists to prevent. → "On an HTTP 400/404 from `threads` for a `.label` folder, reload `labels.list` once. If the label is gone, treat it as missing (empty page, purge)."
- 🟡 [§6 AC2, AC3, AC5, AC8] `FixtureTransport` returns the same `threads` body for every query (`GmailTestSupport.swift:58`) and can't model two accounts with different label sets or history. Multi-account tests use `HubAPI` with `apis[$0]` (`MailHubTests.swift:6,88`). Sync tests use `SyncTestAPI` (`GmailSyncTests.swift:377`). → Name those fakes in the matrix: AC2/AC3 use two `HubAPI`s conforming to `GmailLabelListing`; AC5/AC8 use `SyncTestAPI` plus `GmailCache.inMemory()`. Keep `FixtureTransport` only for the `labels.list` request shape (`fields`, `type == "user"` filter) and the "no `threads` request" assertion. This also means "fakes need not conform" is true for production fakes only; the test fakes do conform.
- 🟡 [§3 AC3, Impacted code] "the empty-folder placeholder" for a label folder isn't defined. `ConversationListView.swift:212–224` falls through to "No archived mail" / "Archived conversations appear here." → Add `ConversationListView.swift` to Impacted code and specify the text, e.g. "No conversations labelled \(title)" with the label's symbol.
- 🟢 [§4 Pins] `MailCommands` also needs the pinned list. It already uses `@AppStorage` (`MailCommands.swift:30`), so add it to the list of readers.
- 🟢 [§4] `Mailbox.label` equality is case-sensitive, but matching is case-insensitive. Say that the associated value is the pinned string exactly as stored, and that the picker de-duplicates names case-insensitively, so "Notes" and "notes" never become two folders.
- 🟢 [§4] Line references: the `rebuild` sort by `rawValue` is at `GmailSync.swift:163`, not 165, and `rebuild` starts at line 157. The behaviour described is correct.
- 🟢 [§7 Q1] `bubble.left.and.bubble.right`, `wrench.and.screwdriver`, `person.2`, `note.text` and `tag` are all long-standing SF Symbols. The question can close once the AC1 manual check is done.
- 🟢 [§2 Non-goals] Archive is disabled in label folders (`canArchive` is Inbox-only). Say so explicitly, so the builder doesn't "fix" it.

## Questions for the author
- Are you happy for the label map to live in `GmailAPI` (per account, lazily loaded) instead of `GmailReaderStore`? This is the simplest fix for 🔴 1 and 🔴 2.
- Trashing from a label folder: should it be allowed? It is allowed by today's code. The thread disappears from the folder and Undo restores it.
- §7 Q2 (picker offline or signed out) is still open. "Pinned names plus labels found this session" is a reasonable default. Confirm it so the phase doesn't have to guess.

## Revision checklist
- [ ] §4: move the name-to-ID map into `GmailAPI`; `threads` short-circuits unresolved labels for both listing and search
- [ ] §4: the coordinator loads the full map into every batch when label folders are cached; `applySync` purges unresolved label folders instead of recomputing them; add the relaunch-sync test
- [ ] §4/AC3: the requested unresolved label writes an empty snapshot so `synchronize` terminates
- [ ] §4: `belongs(to: .label)` excludes SPAM/TRASH; extend the AC5 fixture
- [ ] §4: `MailHub.setPinnedLabels` as the single writer; pass `hub` to `GeneralSettings`; pass the pinned set into the coordinator
- [ ] §4/AC7: cancel sync before purging
- [ ] §5/AC8: reload `labels.list` once on a 400/404 for a label folder
- [ ] §6: name `HubAPI`/`SyncTestAPI` for the multi-account and sync tests
- [ ] AC3: define the label empty-state text; add `ConversationListView.swift` to Impacted code
- [ ] Nits: `MailCommands` reader, case de-duplication, line numbers, close Q1, archive non-goal

---

## Round 1 — 2026-12-08

# Critique: F02 Gmail label folders in the sidebar (spec v0.1) — Round 1 — 2026-12-08

**Score:** NOT READY
**Summary:** The user-facing behaviour is clear and well scoped, and the cited code paths are accurate (`MailModels.swift:3`, `GmailAPI.swift:171`, `GmailSync.swift:241`, `labels/INBOX` at line 217). But the core design is still an open question. The spec doesn't settle how `Mailbox` carries a label. More seriously, it leaves out how a per-account label ID reaches `belongs(to:)`, which runs inside `GmailCache.applySync`'s static DB write with no API or account map in scope. It also misses that the account-wide `rebuild` path re-snapshots every cached folder, so a deleted or unpinned label can break Inbox sync for that account. Settle these three points in the spec before phase 1.

## Issues
- 🔴 [§4 Design, §7 Q2] The `Mailbox` shape is deferred to "a design pass in phase 1", and everything else depends on it. Facts the builder needs: `CaseIterable` and `RawRepresentable` cannot be synthesized for an enum with an associated value. `allCases` is used in `MailComponents.swift:139`, `MailCommands.swift:69`, `Tests/GmailAPITests.swift:23` and `Tests/GmailUnreadCountTests.swift:73`. `Mailbox(rawValue:)` is used in `GmailCache.swift:325,356`, and `rawValue` in `GmailSync.swift:165` and `Tests/GmailSyncTests.swift:405`. → Decide it in the spec. Suggested wording: "`Mailbox` gains `case label(String)` (the Gmail label name). It drops the synthesized `String`/`CaseIterable` conformance and hand-writes `rawValue` (`label:<name>` for labels, the current strings for system folders, so existing cache rows still load) and `init?(rawValue:)`. A `static let system: [Mailbox]` replaces `allCases` at the four call sites. Hand-write the `title` and `symbol` switches. `id`, `Hashable` and `Sendable` stay." This is the smallest edit to an upstream-owned file. Making `Mailbox` a struct or adding a parallel `Folder` type touches far more upstream code.
- 🔴 [§4 Label IDs, AC5] The spec says "membership for incremental sync is computed with that account's name-to-ID map", but `belongs(to:)` is called in `GmailCache.applySync` (`GmailCache.swift:356–372`) inside `database.write`, a `nonisolated static` context with no access to `GmailAPI`. Nothing says where the map lives or how it gets there. → Pick one and state it: (a) carry the map in the sync batch: add `var labelIDs: [String: String]` to `GmailSyncBatch`, have the coordinator fill it from the reader's resolved map, and change `belongs(to:labelIDs:)`. Or (b) key the cached folder by the account's label ID (`label-id:Label_123`) so `belongs` needs no map. That would make `Mailbox` per account, which conflicts with `MailHub.changeMailbox` passing one value to all readers. (a) is the smaller change. Also say who owns the in-memory map (suggest `GmailReaderStore`, filled on the first label-folder open and invalidated on sign-out or account reset).
- 🔴 [§4, AC3, AC8] `GmailSyncCoordinator.rebuild` (`GmailSync.swift:161–166`) snapshots **every** folder in `folderState`, not just the open one. If the cache still holds a label folder whose label was deleted in Gmail, `threads?labelIds=<stale id>` fails (Gmail answers 400 for an unknown label). The whole account's rebuild then throws, Inbox sync for that account breaks, and the next refresh loops on the same error. AC3 only covers the open folder. → Add rules: "A label folder that the account doesn't have returns an empty page without calling `threads` and is never an error. On unpin, and when a label vanishes from `labels.list`, delete that account's `folderState` and `folderEntries` rows for that key. `rebuild` only snapshots label folders that are currently pinned and resolved." Add an AC and test: "GIVEN a cached label folder whose label was deleted, WHEN history expires and the account rebuilds, THEN Inbox still syncs."
- 🟡 [AC1 vs AC8, §2] AC1 shows the four default labels "out of the box" whether or not any account has them. AC8 implies a label is removed from the sidebar when "no signed-in account has it". Before `labels.list` returns (launch, offline, signed out) the sidebar state is undefined. → State one rule, for example: "The sidebar shows every pinned name, always. Selecting one that no account has shows the empty-folder placeholder." AC8's second trigger then becomes "falls back to Inbox only when unpinned". Or, if hiding is wanted: "Pinned labels show once at least one account's `labels.list` has loaded and contains them. Until then they're hidden." Either way, AC1 needs a GIVEN about which labels the accounts have.
- 🟡 [§4 Label IDs] A new endpoint on `GmailAPI` "plus a FixtureTransport case" understates the work. If `labels()` goes on `GmailReading`, every fake has to implement it: `GmailTestSupport.swift:149,211`, `SelectionRegressionMail`, `GmailInboxPreviews`. → Put it on a separate protocol (for example `GmailLabelListing`), like `GmailSearching` does, or give it a default extension that returns `[]`. Also say that `labels.list` is called with `fields=labels(id,name,type)` and that only `type == "user"` is kept. That keeps system labels out of the picker (AC4).
- 🟡 [§4 Pins] `@AppStorage` cannot store `[String]`. The existing `SettingsKey` keys are all scalars. The verification matrix also tests a "pin store" type that the design never defines. → Specify a small `PinnedLabels` value type with `RawRepresentable<String>` (for example JSON or newline-joined), read with `@AppStorage(SettingsKey.pinnedLabels)` in `GeneralSettings`, `MailboxSidebar`'s parent and `MailCommands`. Tests should cover the encode/decode and default, not `UserDefaults.standard`.
- 🟡 [AC3] "a refresh does not retry B in a loop" can't be observed as written. → Make it "B makes no `threads` request for this folder (check `FixtureTransport.requests`), and B's `mailboxError` stays nil".
- 🟡 [§5 Performance] "label folders add no work for accounts when not opened" is false once a folder is cached. `rebuild` re-snapshots it and `applySync` evaluates membership for it on every sync. → Reword: "No work until a label folder is first opened in a session. After that it costs one extra snapshot on rebuild, like other cached folders."
- 🟡 [§7 Q4, §2] Name matching and nested labels are undecided. Gmail names nested labels `Parent/Child`. A pinned "Notes" must not match "Projects/Notes", and the picker needs to show full paths. → Decide: exact full-name match, case-insensitive. The picker lists full paths and the sidebar shows the full path as the title. Move this from open questions into §4.
- 🟡 [§6 AC1] "distinct line-art icons (outline symbols, not filled)" has no check written as steps. → Add a manual step: "Launch with no stored pins → sidebar shows the 11 items in order; the four label icons are `bubble.left.and.bubble.right`, `wrench.and.screwdriver`, `person.2`, `note.text`, none `.fill`." The unit test can assert the symbol names. Close §7 Q1 before build.
- 🟢 [§4 Impacted code] `SelectionRegressionMail.mailbox` already has a `default: return false` (line 89), so it only needs changing if the new label protocol is added to its conformance. Say which.
- 🟢 [§2 Non-goals] Add: "No persistence of the selected folder across launches (stays Inbox, as today)", "No label folders in the Dock badge or `sidebarBadges`", and "Label folders are not offered as a search scope beyond the existing *this folder* scope."
- 🟢 [AC7] The shortcut numbering is already generic (`MailCommands.swift:33` maps an index to a digit). Only the iterated list changes, so the "shortcut mapping helper" test is really a test of the ordered folder list. Merge it with the AC1 test.

## Questions for the author
- Should pinned labels that no account has be shown (empty folder) or hidden? This decides AC1 and AC8.
- When the user unpins a label, should its cached threads be purged right away? (Recommended: yes, so rebuild stays small and safe.)
- Should nested labels be pickable at all, and should the sidebar show `Parent/Child` or just `Child`?
- Is losing ⌘8/⌘9 for Junk and Trash acceptable? (§7 Q5, still open.)

## Revision checklist
- [ ] §4: decide the `Mailbox` shape (`case label(String)`, hand-written `rawValue`/`init?(rawValue:)`, `Mailbox.system` replaces `allCases`) and list the call sites
- [ ] §4: specify how the label name-to-ID map reaches `belongs(to:)` in `applySync` (batch field), and who owns and invalidates the map
- [ ] §4 and new AC: missing label → empty page, no request, no error; purge folder rows on unpin or vanish; `rebuild` skips unresolved label folders
- [ ] Reconcile AC1 and AC8 on showing or hiding pinned labels with no matching account
- [ ] §4: put `labels.list` on its own protocol; `fields` and `type == "user"` filter
- [ ] §4: define the `PinnedLabels` `RawRepresentable` storage and its test
- [ ] AC3: make "no retry loop" observable through `FixtureTransport.requests`
- [ ] §5: correct the performance claim
- [ ] Decide on name matching and nested labels; move them out of open questions
- [ ] §6: write the AC1 manual icon check as steps; confirm the icons
- [ ] Add the extra non-goals; merge the AC7 test into AC1
