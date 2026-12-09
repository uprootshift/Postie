# Architecture

Native macOS Gmail client in SwiftUI (macOS 26, Xcode 27). Multiple Google accounts merged into one set of
folders, rich-text composer, persistent Outbox, optimistic archive/trash with undo, search, calendar-invite RSVP,
Sparkle updates. Fork of igorkulman/Postie. Sources ~11.5k lines in `Postie/`, 47 test files in `Tests/`.

## Entry points
- `Postie/PostieApp.swift`: `@main`. `LaunchMode` = normal | unitTests | selectionRegression.
  Test and regression modes use `MemoryAccountVault`, no Keychain, no Sparkle, no background sync.
  Scenes: main `Window` (`MailRootView`), composer `WindowGroup` (`ComposeDraft`), `Settings`.
- Build/release: `Postie.xcodeproj`, `Postie.xctestplan` (sets `POSTIE_UNIT_TESTS=1`, parallel),
  `Configuration/` (Info.plist, entitlements, `Google.xcconfig`, `Google.local.xcconfig.example`),
  `scripts/release.sh` (build, sign, notarize DMG), `scripts/package.sh` (Sparkle signature, appcast).
- `web/`: marketing/privacy site. `.github/workflows/deploy-web.yml` deploys it to Netlify. No CI builds or tests.

## Folder map
- `Postie/Gmail/` data layer: `GmailAPI` (REST: Gmail, People, Calendar, behind `GmailTransport`),
  `GmailSync` (history-based incremental sync), `GmailCache` (GRDB SQLite), `MailHub` (central coordinator, 928 lines),
  `GmailReaderStore` (per account), `Outbox`, `DraftRecoveryStore`, `GmailSending`, `AttachmentFiles`, `ContactBook`,
  `GoogleOAuth`, `WebSignIn`, `AccountStore`, `AccountVault`, `MailNetworkFailure`, `Log`, `GmailModels`.
- `Postie/Models/` observable view models and pure logic: `InboxModel` (per-window selection/actions),
  `ConversationSelection`, `MailRemovalUndo`, `DraftSession`, `DockBadge`, `UpdaterModel` (Sparkle), `Generation`,
  text-size models, `MailModels`; fixtures `SampleMail`, `CalendarPreviewData`, `SelectionRegressionMail`.
- `Postie/Views/` SwiftUI: `MailRootView`, `GmailInboxView`, `ConversationListView`, `ThreadDetailView`,
  `ComposerView`, `HTMLEditor`, `HTMLMessageBody`, `SettingsView`, `MailCommands`, calendar/attachment views,
  `GmailSelectionRegressionView`.
- `Postie/Calendar/`: iCalendar parser, invitation, ICS reply builder, Google Calendar events/status/errors.
- `Postie/Localizable.xcstrings`: user-facing strings (`String(localized:)`).

## Data flow
1. `GmailAPI` (actor) sends via injected `GmailTransport` (production: ephemeral `URLSession`); token from an injected closure.
2. `GmailSyncCoordinator` (@MainActor) runs one Task per account; Gmail `history` with stored history ID;
   `historyExpired` triggers resync; commits once via `GmailCacheSession.applySync(GmailSyncBatch)`.
3. `GmailCache` (actor, GRDB `DatabaseQueue`) at `~/Library/Application Support/Postie/mail.sqlite`;
   migrations `mail-cache-v1`, `contacts-v2`; sessions carry a lease UUID, revoked on sign-out. Search results are not cached.
4. `GmailReaderStore` (one per account, in `AccountSession`) feeds `MailHub`, which merges accounts and handles folders,
   search, outbox, drafts, calendar responses, optimistic removals. `InboxModel` per window feeds the views.

## Label folders (F02)
- `Mailbox.label(String)` is a user Gmail label folder; its title is the label's full path (nested labels use `/`), compared ignoring case.
- `Models/PinnedLabels.swift`: the ordered pinned names, stored as JSON in `UserDefaults` (`SettingsKey.pinnedLabels`, default
  Messages, Services, Community, Notes). `Mailbox.folders(pinned:)` gives sidebar and menu order: system folders, then pins.
- `GmailLabelListing` (label API) maps names to Gmail label IDs; sync keeps thread membership per pinned label and skips an account that lacks the label.
- `MailHub.setPinnedLabels` is the only writer: cancels sync, purges unpinned folders' cached rows, falls back to Inbox if one was selected.
  `MailHub.availableLabels` / `loadAvailableLabels()` feed the picker in Settings > General (`LabelFolderSettings`); system labels are never offered.

## Move to label (F03)
- `v` in the focused list opens `MoveToLabelView` (popover). `MoveToLabelOptions` decides the rows; `MailHub.moveOptions` loads each account's label IDs first.
- Pipeline mirrors archive/trash: `InboxModel.move` → `MailHub.move` → `GmailReaderStore.move` → `GmailMutating.modifyMessages` (`messages/batchModify`).
  `GmailConversation.moveChanges` / `moved` hold the per-message rules (received vs sent, drafts untouched) and are the one source for the wire calls and the in-place update.
- Undo: `MailRemovalReceipt.kind` is `archive`, `trash` or `move(to:)`. A move receipt keeps `priorLabels` (INBOX, UNREAD, sort labels) per modified message;
  `restoreRemoval` sends one `modifyMessages` per distinct prior state and never untrashes. Banner icon `folder.fill`, Undo name "Move".

## Account colors (F04)
- `Models/AccountColor.swift`: sRGB color value (hex string round-trip, clamped), fixed `palette`, `automatic(index:used:)` picks the first unused palette color (cycles past eight), `contrastingTextColor` keeps text at 4.5:1 or better.
- `AccountStore.colors` (observed mirror of `UserDefaults` key `accountColors`, account ID to hex): assigned on open and `addAccount`, malformed values reassigned, `setColor` writes, removing an account clears its color, reconnecting keeps it. `MailHub.color(for:)` returns a color only with 2+ accounts.
- `Views/AccountColorPanel.swift`: one helper over `NSColorPanel` for the Settings "Color…" button and context menu; updates only the attached account, detaches on selection change and when Settings closes.
- Display: leading bar on every list row (`MailComponents`, 8 pt, row height unchanged) and a capsule behind the Account line in `ConversationHeaderView`, used in Inbox, Drafts and Outbox.

## Persistence and external APIs
- SQLite cache (GRDB 7.11.1 pinned); Keychain via `KeychainAccountVault`; Outbox and draft recovery files in Application Support.
- Gmail, People v1, Calendar v3 (`calendars/primary/events`, optional scope). OAuth installed-app + PKCE, no secret,
  `ASWebAuthenticationSession`. Sparkle 2.10.0 (feed URL and public key in Info.plist).

## Concurrency
- Actors: `GmailAPI`, `GmailCache`, `OutboxStore`, `DraftRecoveryStore`.
- @MainActor @Observable: `MailHub`, `AccountSession`, `AccountStore`, `InboxModel`, `GmailReaderStore`,
  `GmailSyncCoordinator`, `Outbox`, `DraftSession`, `UpdaterModel`, `CalendarConversationModel`.
- `Generation` (`Models/Generation.swift`) guards stale async results. Time and delivery are injected closures
  (`autoReadDelay`, `now`, `deliver`, `canSend`). Default actor isolation setting: unknown (many types are `nonisolated`).

## Tests
- Swift Testing (`@Suite`, `@Test`, `#expect`, `.timeLimit`), `@testable import Postie`. Target `PostieTests`.
- No network: `Tests/GmailTestSupport.swift` has `GmailFixtures` and `FixtureTransport` (modes normal/empty/invalid/denied/missing,
  records `requests`). Others: `ArchiveFixtureTransport`, `ControlledRemovalAPI`, `ControlledSearchAPI`, `AutoReadCountdown`.
  `GmailCache.inMemory()` replaces the DB.
- Debug harness: `-PostieSelectionRegression` renders `GmailSelectionRegressionView` over `SelectionRegressionMail`
  (manual steps in README; automated in `Tests/GmailSelectionRegressionTests.swift`).

## Conventions
- Logging: `Log.api/.sync/.cache/.accounts/.attachments` (os.Logger, subsystem `sk.kulman.Postie`). Never log content, addresses or tokens.
- Typed error enums (`GmailCacheError`, `GmailSyncError`, `GoogleCalendarError`, `KeychainError`); `MailNetworkFailure.isTransient`.
- DI by protocol (`GmailReading`, `GmailSyncReading`, `GmailMutating`, `GmailSearching`, `AccountVault`, `WebAuthenticating`,
  `GmailTransport`) and init closures (`MailHub.init`: `persistsMail`, `syncsInBackground`, `cache`, `outboxStore`, `recoveryStore`, `makeAPI`).
- `// MARK:` sections; descriptive-sentence commit messages upstream.

## Fragile or untested
- `MailHub.swift`: search, removal, outbox, drafts, calendar, many revision counters.
- `HTMLEditor.swift`, `HTMLMessageBody.swift`: UI-heavy; coverage unknown.
- No tests for `SettingsView`, `WebSignIn`, real Keychain vault, or `scripts/`. Sparkle, notarization, real Google calendar: manual only.
- Known baseline failures: see CLAUDE.md.

## Where features plug in
- New Gmail endpoint: protocol + `GmailAPI` conformance (`Gmail/GmailAPI.swift` ~line 63) + `FixtureTransport` case.
- New cached data: GRDB migration in `GmailCache`. Cross-account logic: `MailHub`. Per-window UI state: `InboxModel`.
- Views in `Views/`, menu commands in `MailCommands.swift`, settings in `SettingsView`, calendar in `Postie/Calendar/`.
