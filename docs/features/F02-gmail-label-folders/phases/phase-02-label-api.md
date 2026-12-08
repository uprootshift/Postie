# F02 Phase 02: Label IDs and label-scoped listing in GmailAPI

- **Status:** TODO
- **Spec:** docs/features/F02-gmail-label-folders/spec.md (v0.4)
- **Covers:** F02-AC3a, F02-AC6, F02-AC8a

## Objective
Teach `GmailAPI` to resolve a label name to its per-account ID and to list and search by it, the foundation for everything else and the first network-facing risk.

## Prerequisites
- Phase 01 DONE (gates green).
- `Mailbox.label(String)` exists.

## Scope
### In scope
- `GmailLabelListing` protocol (like `GmailSearching`): `userLabels() async throws -> [GmailLabel]` and `labelIDs() async throws -> [String: String]` (lowercased full name to ID).
- `GmailAPI` conforms: `labels.list` with `fields=labels(id,name,type)`, keeps `type == "user"`, loaded lazily and kept in the actor; discarded with the instance.
- `threads(in:matching:pageToken:)`: `.label` found in the map uses `labelIds=<id>`; not found returns an empty `GmailPage` before any request, for listing AND search (never widens a search to the whole mailbox).
- On HTTP 400/404 from `threads` for a label folder: reload `labels.list` once; if the label is gone treat it as missing (empty page).

### NOT in scope (do not implement)
- Sync batch or cache changes (phases 03 and 04), hub merging, sidebar, pins, Settings.
- `GmailReading` is not changed; fakes need not conform.

## Acceptance criteria
- [ ] **F02-AC3a** GIVEN an account whose `labels.list` has no "Notes" WHEN `api.mailbox(.label("Notes"), pageToken: nil)` THEN it returns an empty page and `FixtureTransport.requests` has no `threads` request → `GmailLabelAPITests/missingLabelMakesNoThreadsRequest`
- [ ] **F02-AC6** GIVEN label "Services" with ID `Label_7` (looked up as `services`) WHEN listed THEN the `threads` request has `labelIds=Label_7`, and a search in that folder carries `labelIds=Label_7` plus the query → `GmailLabelAPITests/listingAndSearchUseTheLabelID`
- [ ] **F02-AC6** GIVEN an unresolved label WHEN searched THEN an empty page returns and no request is made (the search never covers the whole mailbox) → `GmailLabelAPITests/unresolvedLabelSearchIsEmpty`
- [ ] **F02-AC8a** GIVEN a map holding a label ID that `threads` now rejects with 400 WHEN the folder is listed THEN `labels.list` is requested once more, the label is gone from it, and the result is an empty page with no second `threads` call → `GmailLabelAPITests/staleLabelReloadsOnce`
- [ ] `userLabels()` sends `fields=labels(id,name,type)` and drops system labels and nothing else → `GmailLabelAPITests/userLabelsExcludeSystemLabels`
- [ ] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Gmail/GmailAPI.swift` — protocol, conformance, `threads` label case, 400/404 reload, beside `labels/INBOX` ~line 223 (exists: yes)
- `Tests/GmailTestSupport.swift` — `FixtureTransport` serves `/labels` (exists: yes)
- `Tests/GmailLabelAPITests.swift` — new suite (exists: no (new))

## Technical notes
- `FixtureTransport` (`GmailTestSupport.swift:39`, routes by `url.path.hasSuffix`) returns the same `threads` body for every query. For AC8a it must serve a 400 then a 200 for the same path; if that is awkward, put a small scripted transport inside the new test file instead of bending the shared one.
- Model the new protocol on `GmailSearching` (`GmailAPI.swift:11`) and the label call on `labels/INBOX` (~line 223).
- Gmail label names are case-insensitive for matching; the map key is the lowercased full name (`Projects/Notes`); the pinned string itself is never rewritten.
- Never log label names (CLAUDE.md logging rule).

## Manual checks
1. None (no UI yet).

## Notes (written during the build)

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
