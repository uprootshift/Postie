# F04 Phase 01: Account color model and store

- **Status:** DONE
- **Spec:** docs/features/F04-account-colors/spec.md (v0.3)
- **Covers:** F04-AC1, F04-AC5, F04-AC4a (contrast rule)

## Objective
Give every account a persisted, observable color with automatic assignment, so later phases only have to draw it.

## Prerequisites
- Spec v0.3 APPROVED. Branch `feature/F04-account-colors`.
- `AccountStore` (`restore()`, `accept()`, `remove(_:)`, `setDefault`) exists.

## Scope
### In scope
- `Models/AccountColor.swift` (new): `Sendable`, `Equatable` value with sRGB components 0...1; `#RRGGBB` parse/format (malformed → nil); init from `Color` via `NSColor(color).usingColorSpace(.sRGB)` with clamping; `color: Color`; `contrastingTextColor` (black or white, higher WCAG contrast, gamma-decoded components); `static let palette` (#E5484D, #F2A33A, #3FA34D, #2F80ED, #8E5BD9, #14A3A3, #D6559B, #8C7A5B); `static func automatic(index:used:)`: first palette color not in `used`, else `palette[index % palette.count]`.
- `AccountStore`: observed `private(set) var colors: [String: AccountColor]`, loaded from `defaults` in `init` (new key beside `defaultAccountKey`, malformed values dropped), `color(for:) -> AccountColor?`, `setColor(_:for:)` (ignores IDs not in `accounts`; updates `colors` and `defaults`), assignment for accounts lacking a color in `restore()` and `accept()` (by index in `accounts`), removal in `remove(_:)` only after `vault.delete` succeeds.

### NOT in scope (do not implement)
- Any UI, `MailHub.color(for:)`, the color panel (phases 02 to 04).

## Acceptance criteria
- [x] **F04-AC1** GIVEN three accounts with no stored colors WHEN `restore()` runs THEN they get palette colors 1 to 3 in the order added, and a second store on the same defaults sees the same colors → `AccountStoreTests/colorsAssignedDistinctAndPersisted`
- [x] **F04-AC1** GIVEN two accounts WHEN a third is added through `addAccount` (scripted `FakeWebSignIn`) THEN it takes the first unused color; a malformed stored value is reassigned → `AccountStoreTests/colorsAssignedDistinctAndPersisted`
- [x] **F04-AC1** GIVEN more accounts than palette colors WHEN assigning THEN the account at index `i` gets `palette[i % palette.count]` and nothing crashes → `AccountColorTests/automaticAssignment`
- [x] **F04-AC4a** GIVEN a sweep of colors (every palette color plus a grid of sRGB values) WHEN the text color is chosen THEN its WCAG contrast against the color is at least 4.5:1 → `AccountColorTests/contrastingTextMeetsRatio`
- [x] **F04-AC2 (store half)** GIVEN an account WHEN `setColor` is called THEN `color(for:)` returns it, it survives a new store on the same defaults, an unknown ID is ignored, and hex round-trips with clamping → `AccountStoreTests/setColorPersists`, `AccountColorTests/hexRoundTripAndClamp`
- [x] **F04-AC5** GIVEN an account with a custom color WHEN it is removed THEN its color is gone (a re-added account gets a fresh one); WHEN the vault delete throws THEN the color stays; WHEN it is reconnected THEN the color stays → `AccountStoreTests/removeClearsColorReconnectKeepsIt`
- [x] Phase gate green (Build + Test; Lint none). Only the two known baseline failures in CLAUDE.md may remain red.

## Files to create/modify
- `Postie/Models/AccountColor.swift` — value type, palette, assignment, contrast (exists: no (new))
- `Postie/Gmail/AccountStore.swift` — `colors`, API, assignment, removal (exists: yes)
- `Tests/AccountColorTests.swift` — pure tests (exists: no (new))
- `Tests/AccountStoreTests.swift` — store tests and a small `FailingDeleteVault` wrapping `MemoryAccountVault` whose `delete` throws (exists: yes)

## Technical notes
- Copy the `storedDefaultID` pattern (`AccountStore.swift:26, 49, 71-75`): an observed mirror loaded in `init`, written together with `defaults`.
- `accounts` is sorted by `addedAt`; the index in that order is the assignment index. `restore()` may assign several at once: compute `used` incrementally.
- Tests use `UserDefaults(suiteName: "postie-tests-\(UUID().uuidString)")` as `makeStore` does. Suites need `@MainActor` when they touch the store (see `AccountStoreTests`); keep `AccountColorTests` non-isolated if it compiles.
- Single Swift Testing filters need trailing parens: `-only-testing:PostieTests/AccountColorTests/automaticAssignment()`.
- Never log addresses.

## Manual checks
1. None (no UI yet).

## Notes (written during the build)
<!-- Discoveries, failed approaches, decisions. Read this before resuming. -->
- Verifier: PHASE COMPLETE (no fix list). Gate: build green; only the two known baseline failures red.
- API for later phases: `AccountStore.color(for:) -> AccountColor?`, `setColor(_:for:)`, observed `colors`; `AccountColor` has `color`, `contrastingTextColor`, `hex`, `init(_ color: Color)`. Defaults key: `accountColors` (ID to `#RRGGBB`).
- `AccountStoreTests.makeStore` now takes `vault: any AccountVault` and `defaults:` (for sharing defaults across stores).
- AC1 store, AC2 store half and AC5 were implemented in one GREEN step and one commit (shared `colors` mirror).

## Done when
All boxes checked, verifier reports PHASE COMPLETE, phase gate green, code committed.
