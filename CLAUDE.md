<!-- dev-process:start — maintained by /dev-setup. Keep this section under ~60 lines. -->
## Dev process

- Process: `docs/PROCESS.md`. Current state: `docs/PROGRESS.md` (read the `## Now` block first).
- Codebase map: `docs/ARCHITECTURE.md`. Read it before planning changes.
- Stack: `Swift/SwiftUI macOS app (Xcode 27, macOS 26), GRDB + Sparkle via SwiftPM, Swift Testing`
- Repo mode: `fork`
- Upstream PRs: `no`
- Base branch for features: `dev`
- Upstream (fork mode only): `igorkulman/Postie`, mirrored to local `main`. Never commit on `main`.
- Planning paths: `docs/`, `CLAUDE.md`, `.claude/`
- Planning-only commits use the prefix `plan(F0N): …`. Code commits use `F0N-PNN: …`.

## Commands
The only commands skills, hooks and the verifier may use for gates. Verified by /dev-setup on 2026-12-08.
All need `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (xcode-select points at Command Line Tools).

- Build: `xcodebuild build -project Postie.xcodeproj -scheme Postie -destination 'platform=macOS,arch=arm64' SWIFT_ENABLE_BATCH_MODE=NO -quiet` (~4s warm)
- Test (all): `xcodebuild test -project Postie.xcodeproj -scheme Postie -destination 'platform=macOS,arch=arm64' SWIFT_ENABLE_BATCH_MODE=NO` (~22s)
- Test (one): `xcodebuild test -project Postie.xcodeproj -scheme Postie -destination 'platform=macOS,arch=arm64' SWIFT_ENABLE_BATCH_MODE=NO -only-testing:PostieTests/{TEST}` (`{TEST}` = `Class` or `Class/method`)
- Lint: none
- Format: none — do not reformat
- Run locally: open `Postie.xcodeproj` in Xcode, scheme Postie, My Mac. Debug harness without a mailbox: launch with `-PostieSelectionRegression`.

Every command carries `SWIFT_ENABLE_BATCH_MODE=NO`: Xcode 27.2's batch compile intermittently fails the test target with "'nonisolated' modifier cannot be applied" on `FixtureTransport` (`Tests/GmailTestSupport.swift`), depending on how files are grouped. The flag avoids it and changes no check.

## Known baseline failures (red as of 2026-12-08, upstream code)
Gate = no failures beyond these two:
- `GmailSendingTests/mimeStructure`: test assumes a UTC-or-east timezone. Passes with `TEST_RUNNER_TZ=UTC` prefixed to the command.
- `ConversationListLayoutTests/insertedNotification`: times out waiting for row height to grow after the text-size preference changes. Cause unknown.

## Project rules
- Match existing style; copy the nearest existing example of the pattern you need.
- Never reformat code you aren't otherwise changing.
- Secrets: `Configuration/Google.local.xcconfig` (optional, gitignored); never read, print or commit it.
- Signing team is `6NDA66Q7LY` (bundle id `amorris.Postie`); the project's team settings were edited locally. Don't revert them.
- Tests must not use the network or real Keychain: use `FixtureTransport`, `GmailCache.inMemory()`, `MemoryAccountVault`.
- Logging never includes mail content, addresses or tokens.
<!-- dev-process:end -->
