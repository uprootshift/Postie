# F04 Phase 03: Header pill in the detail view

- **Status:** DONE
- **Spec:** docs/features/F04-account-colors/spec.md (v0.3)
- **Covers:** F04-AC3a (hub rule), F04-AC4

## Objective
Show the Account line in a capsule of the account's color with readable text, for every folder that shows the line, only with 2+ accounts.

## Prerequisites
- Phase 02 DONE (gates green).
- `AccountColor.contrastingTextColor` exists.

## Scope
### In scope
- `MailHub.color(for accountID:) -> AccountColor?` next to `email(for:)` (`MailHub.swift:555`): nil unless `hasMultipleAccounts` (line 511) or the account has no color.
- `GmailConversationView` (`ConversationDetailView.swift:81-111`) reads it next to `email(for:)`; `ThreadDetailView` passes it, gated by `showsAccountContext`, to `ConversationHeaderView`; the header wraps the Account text in a `Capsule` filled with the color, text in the contrasting color. Drafts and Outbox included. No color: today's look.

### NOT in scope (do not implement)
- The list bar (phase 04); Settings changes (phase 02).

## Acceptance criteria
- [x] **F04-AC3a** GIVEN one account WHEN `hub.color(for:)` is called THEN nil; GIVEN two accounts THEN each account's own color, and a color change shows through → `MailHubTests/accountColorOnlyWithMultipleAccounts`
- [x] **F04-AC4** GIVEN 2+ accounts and an open thread (Inbox, Drafts or Outbox) WHEN the header shows "Account: <email>" THEN it is in a capsule of the account's color with contrasting text → manual checks below (text rule: `AccountColorTests/contrastingTextMeetsRatio`)
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Gmail/MailHub.swift` — `color(for:)` (exists: yes)
- `Postie/Views/ConversationDetailView.swift` — read and pass the color (exists: yes)
- `Postie/Views/ThreadDetailView.swift` — pass through `showsAccountContext` (exists: yes)
- `Postie/Views/ConversationHeaderView.swift` — capsule (exists: yes)
- `Tests/MailHubTests.swift` — `accountColorOnlyWithMultipleAccounts` (exists: yes)

## Technical notes
- Copy how `accountEmail` travels (`ConversationDetailView.swift:97,108`, `ThreadDetailView.swift:40`, `ConversationHeaderView.swift:11,27`).
- Previews exist in `ThreadDetailView.swift` (lines ~238, 268); add a color to one so the pill is previewable.
- `MailHubTests` has `HubAPI` fakes; build a hub with two sessions as the existing multi-account tests do.

## Manual checks
1. With 2+ accounts, open a thread from each account in Inbox: the pill matches the Settings circle.
2. Pick a very light and a very dark color in Settings: pill text is black / white and readable.
3. Open a draft and an Outbox item: pill present.

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->
- `MailHub.color(for:)` returns `AccountColor?` (not `Color?`) so the header can use `.color` and `.contrastingTextColor`. Verifier: acceptable.
- Test filter for one Swift Testing test needs the `()` suffix (`.../accountColorOnlyWithMultipleAccounts()`); without it zero tests run and it looks green.
- Verifier (round 1): AC3a PASS, no code defects; AC4 manual checks 1-3 confirmed by Adam (2026-12-09). Gate: only the two baseline failures red.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
