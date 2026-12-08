# F02 Phase 01: Mailbox model with label case

- **Status:** TODO
- **Spec:** docs/features/F02-gmail-label-folders/spec.md (v0.4)
- **Covers:** F02-AC1a

## Objective
Give `Mailbox` a `label(String)` case with stable raw values, titles and icons, and replace `allCases` with `Mailbox.system`, changing no visible behaviour.

## Prerequisites
- Baseline: only the two known failures in CLAUDE.md are red.

## Scope
### In scope
- `case label(String)`; hand-written `rawValue` (system folders keep today's strings, labels are `label:<name>`) and `init?(rawValue:)` (empty name or unknown string gives nil).
- `static let system: [Mailbox]` (Inbox, Drafts, Outbox, Sent, Archive, Junk, Trash) replacing `allCases` at its four call sites. `id`, `Hashable`, `Sendable` stay.
- `title` is the label name; `symbol` is `bubble.left.and.bubble.right`, `wrench.and.screwdriver`, `person.2`, `note.text` for Messages, Services, Community, Notes (matched case-insensitively), else `tag`.
- The smallest edits so every exhaustive `switch` on `Mailbox` still compiles: `GmailAPI.threads` returns an empty page for `.label`, `belongs(to:)` returns false for `.label`. Real behaviour comes in phases 02 and 03.

### NOT in scope (do not implement)
- Sidebar or menu showing labels (phase 05), label ID lookup (phase 02), sync membership (phase 03), pins (phase 05).

## Acceptance criteria
- [ ] **F02-AC1a** GIVEN the system folders and a label WHEN `rawValue` and `init?(rawValue:)` are used THEN system raw values equal today's strings (`Inbox`, `Drafts`, `Outbox`, `Sent`, `Archive`, `Junk`, `Trash`) and round-trip; `.label("Notes").rawValue == "label:Notes"` round-trips; `Mailbox(rawValue: "label:")` and unknown strings are nil → `MailboxTests/rawValuesAreStableAndRoundTrip`
- [ ] **F02-AC1a** GIVEN `Mailbox.system` WHEN listed THEN it is the seven system folders in today's order → `MailboxTests/systemFoldersKeepTheirOrder`
- [ ] **F02-AC1a** GIVEN the four default names (any case) and another label WHEN `symbol` and `title` are read THEN the four get the four outline symbols above, the other gets `tag`, and the title is the label name → `MailboxTests/labelTitlesAndSymbols`
- [ ] Characterization: all existing tests pass unchanged after `allCases` becomes `system` (the diff in `GmailAPITests` and `GmailUnreadCountTests` is only that rename)
- [ ] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Models/MailModels.swift` — enum change (exists: yes)
- `Postie/Views/MailComponents.swift` — `Mailbox.allCases` to `Mailbox.system`, ~line 139 (exists: yes)
- `Postie/Views/MailCommands.swift` — same, ~line 69 (exists: yes)
- `Postie/Gmail/GmailAPI.swift` — `.label` empty-page case in `threads`, ~line 176 (exists: yes)
- `Postie/Gmail/GmailSync.swift` — `.label` false in `belongs(to:)`, ~line 241 (exists: yes)
- `Tests/MailboxTests.swift` — new `@Suite` for the three tests (exists: no (new))
- `Tests/GmailAPITests.swift` — `allCases` to `system`, line 23 (exists: yes)
- `Tests/GmailUnreadCountTests.swift` — `allCases` to `system`, line 73 (exists: yes)

## Technical notes
- Pin current behaviour first: the raw-value test is written against today's `Mailbox` and must pass before the enum changes (characterization), so a cache row written by an old build still loads.
- Users of `rawValue` / `Mailbox(rawValue:)`: `GmailCache.swift:325,356`, `GmailSync.swift:163`, `Tests/GmailSyncTests.swift:405`. They keep working with the hand-written conformance; do not edit them.
- `Mailbox` is no longer `CaseIterable`; grep for `allCases` and any generic `RawRepresentable` use before finishing.
- Match the doc-comment style in `MailModels.swift` ("The raw value is persisted and must stay stable").

## Manual checks
1. None (no visible change). Launch with `-PostieSelectionRegression`: sidebar still shows the seven folders.

## Notes (written during the build)

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
