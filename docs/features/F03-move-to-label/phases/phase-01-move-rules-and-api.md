# F03 Phase 01: Per-message move rules and the batchModify call

- **Status:** DONE
- **Spec:** docs/features/F03-move-to-label/spec.md (v0.5)
- **Covers:** F03-AC2a, F03-AC3a, F03-AC6a

## Objective
Pin down, as pure logic plus one new Gmail call, exactly which labels change on which messages, so every later phase builds on tested rules. This is the riskiest unknown (the endpoint and the received/sent split), so it comes first.

## Prerequisites
- F02 in `dev` (`PinnedLabels.defaultNames`, `GmailLabelListing`, `FixtureTransport`).
- No earlier F03 phase.

## Scope
### In scope
- `GmailConversation.moved(to targetID: String, sortIDs: Set<String>, fromSent: Bool) -> GmailConversation`, plus a per-message change list (message ID, add set, remove set) the calls are built from. Rules per spec §1: outside Sent, add the target to received messages and remove UNREAD from them; remove INBOX and the other sort labels from every non-draft message; SENT and DRAFT never change; the Inbox target adds INBOX and removes all four sort labels. In Sent (`fromSent`), only sent messages change and nothing is marked read.
- `GmailMutating.modifyMessages(ids:add:remove:)` and its `GmailAPI` implementation: one `POST messages/batchModify` with `ids`, `addLabelIds`, `removeLabelIds`, `retryTransportErrors: true`.
- Every `GmailMutating` conformer compiles: `SelectionRegressionMail`, and the test fakes in `GmailMutationTests`, `MailHubTests`, `InboxAutoReadTests`, `ControlledRemovalAPI`.
- `SelectionRegressionMail.modifyMessages` applies add/remove per message to its stored threads and records the change (as `archive` does at `SelectionRegressionMail.swift:103`).

### NOT in scope (do not implement)
- Name-to-ID resolution, popover, hub or reader changes, undo (later phases).
- Changing `setLabel`, `archive` or `trash`.

## Acceptance criteria
- [x] **F03-AC2a** GIVEN a thread with a read and an unread received message, a sent reply carrying SENT and a sort label, and a draft WHEN moved to a different sort label Y THEN received messages get add Y and lose INBOX, the other sort labels and UNREAD, the sent reply loses INBOX and every sort label but keeps SENT, the draft is unchanged → `MoveToLabelTests/moveToSortLabelRules`
- [x] **F03-AC3a** GIVEN a thread carrying any combination of the four sort labels (parameterised, including all four) with a sent reply carrying some WHEN moved to Inbox THEN received messages gain INBOX and lose all four, the sent reply loses all four and keeps SENT, drafts unchanged → `MoveToLabelTests/moveToInboxRemovesEverySortLabel`
- [x] **F03-AC6a** GIVEN a thread with two sent messages and one unread received message, `fromSent: true` WHEN moved to a sort label THEN only the two sent messages get the label and lose INBOX and the other sort labels; the received message keeps INBOX and UNREAD → `MoveToLabelTests/moveFromSentTouchesOnlySent`
- [x] **F03-AC2a** (API) GIVEN `modifyMessages(ids:add:remove:)` WHEN called THEN one POST to `messages/batchModify` carries `ids`, `addLabelIds`, `removeLabelIds` (empty lists omitted or empty, matching Gmail) → `GmailLabelAPITests/batchModifyRequest`
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Gmail/GmailModels.swift` — `moved(...)` extension on `GmailConversation` and the change list (exists: yes)
- `Postie/Gmail/GmailAPI.swift` — `GmailMutating.modifyMessages` and the actor implementation beside `setLabel` (exists: yes)
- `Postie/Models/SelectionRegressionMail.swift` — `modifyMessages` (exists: yes)
- `Tests/MoveToLabelTests.swift` — rules tests (exists: no (new))
- `Tests/GmailLabelAPITests.swift` — request-shape test with `FixtureTransport` (exists: yes)
- `Tests/GmailMutationTests.swift`, `Tests/MailHubTests.swift`, `Tests/InboxAutoReadTests.swift`, `Tests/ControlledRemovalAPI.swift` — add the new protocol method to each fake (exists: yes)

## Technical notes
- Copy `post(path:body:)` (takes `[String: [String]]`) like `archive` and `setLabel` at `GmailAPI.swift:349-354`; the batchModify endpoint is new here, so the request-shape test is how it is confirmed (spec §4). If Gmail needs different JSON, note it here.
- SENT and DRAFT are label IDs on `GmailMessage.labelIDs`; a received message has neither. A self-addressed message has SENT and INBOX: it is a sent message and loses INBOX under the move rules.
- Sort-label IDs are passed in; this phase does not resolve names.
- Test suites use Swift Testing with `@Suite` and `@Test`, like `MailUndoOrderingTests`.

## Manual checks
1. None (no UI yet).

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->
- API: `moveChanges(to:sortIDs:fromSent:)` returns `[GmailMessageChange]` (messageID, add, remove), effective changes only (labels already present or absent are dropped; unchanged messages omitted). `modifyMessages(ids:add:remove:)` takes `[String]` lists and sends all three keys.
- Target may be a sort label ID or "INBOX". Sent messages never gain INBOX outside Sent; from Sent, an Inbox target adds INBOX to sent messages (spec silent; no AC).
- Test suites here need explicit `@MainActor` (default isolation is MainActor); without it the compiler gives bogus `nonisolated` errors in GmailTestSupport.swift.
- `SelectionRegressionMail.modifyMessages` has no test.

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
