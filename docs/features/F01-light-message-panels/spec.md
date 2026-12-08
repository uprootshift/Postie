# F01: Light message panels

- **Status:** DRAFT
- **Version:** v0.1
- **Owner:** Adam Morris
- **Branch:** feature/F01-light-message-panels
- **Related:** fork-only (no upstream PR)

## 1. Problem and outcome
- **User story:** As a Postie user on a dark-mode Mac, I want the message list and the selected message to always look light so that mail (especially HTML mail designed for white backgrounds) reads as its sender intended, while the folder sidebar stays with the system appearance.
- **Why now:** Personal preference for the fork; mail bodies are authored for light backgrounds.
- **Success looks like:** With the setting on and the system in dark mode, the sidebar is dark and the message list and message panel are light. With it off, nothing changes.

Terms: panel A = `MailboxSidebar`, panel B = `ConversationListView`, panel C = `ConversationDetailView` (all in `GmailInboxView`'s `NavigationSplitView`).

## 2. Scope
### In scope
- A General settings toggle "Always show message list and messages in light mode", stored in UserDefaults, default off.
- When on, panel B and panel C render with light appearance regardless of system appearance. This includes everything inside them: rows, search header, notices and banners, status tray (undo/queued cards), headers, calendar cards, attachments, outbox banner and the message body web view.

### Non-goals (explicitly NOT doing)
- Panel A (sidebar), the window toolbar and the search field stay with the system appearance.
- Composer window and its editor, Settings window: unchanged.
- No "always dark" option, no per-account or per-message choice, no change to how email HTML is styled beyond using the light scheme.
- No new color themes or custom colors.

## 3. Acceptance criteria

**F01-AC1: Setting defaults to off**
- GIVEN a fresh install or no stored value
- WHEN the app reads the setting
- THEN light mode is off and panels B and C follow the system appearance as today

**F01-AC2: Panels B and C light when on**
- GIVEN the setting is on and the system appearance is dark
- WHEN the main window shows a mailbox
- THEN the message list and the message panel have a light effective appearance

**F01-AC3: Sidebar unaffected**
- GIVEN the setting is on and the system appearance is dark
- WHEN the main window shows a mailbox
- THEN the folder sidebar and window toolbar keep the dark appearance

**F01-AC4: Message body renders light**
- GIVEN the setting is on and the system appearance is dark
- WHEN a message with HTML is opened
- THEN the body document uses `color-scheme: light` and its web view has light appearance

**F01-AC5: Overlays follow the panels**
- GIVEN the setting is on and the system is dark
- WHEN an undo or queued notice, error banner or outbox banner appears over panel B or C
- THEN it renders with light appearance

**F01-AC6: Live toggle**
- GIVEN the main window is open with a message selected
- WHEN the user switches the setting on or off in Settings
- THEN panels B and C change appearance immediately with no restart, and the selection and scroll position are kept

**F01-AC7: Light system is a no-op**
- GIVEN the system appearance is light
- WHEN the setting is on or off
- THEN nothing visibly changes and nothing breaks

## 4. Approach (fit with the existing code)
- **Design:** Add `SettingsKey.lightMessagePanels` (`Postie/Views/SettingsView.swift:3`) and a Toggle in `GeneralSettings` (line ~143) beside the dock-badge toggle. In `GmailInboxView` (`Postie/Views/GmailInboxView.swift:47-63`) read it with `@AppStorage` and apply a light color scheme to the content and detail columns only (not the sidebar). `HTMLMessageBody` already reads `\.colorScheme` (line 8) and sets the web view appearance (line ~251), so it follows once the environment is light.
- **Mechanism risk:** `.environment(\.colorScheme, .light)` / `.preferredColorScheme` may not reach the AppKit-backed `List` (NSTableView) or may leak to the whole window. Fallback: an `NSViewRepresentable` setting `NSAppearance(named: .aqua)` on the column's hosting view, as `HTMLMessageBody` does for its web view. Decide in phase 1 by experiment.
- **Impacted code:** `Postie/Views/SettingsView.swift`, `Postie/Views/GmailInboxView.swift`, possibly `Postie/Views/NativeListRowSizing.swift` (reaches the NSTableView), `Postie/Views/HTMLMessageBody.swift`. New: a small helper holding the preference key/logic so it is testable (SettingsView itself has no tests).
- **Data / contracts:** one Bool in UserDefaults (`lightMessagePanels`, default false). No migration.
- **Dependencies:** none.
- **Alternatives considered:** whole-window `preferredColorScheme(.light)`: rejected, sidebar must follow the system. Always-on without a setting: rejected by the user.

## 5. Norms and safeguards
- **Conventions:** `SettingsKey` constants, `@AppStorage`, `String(localized:)` for the toggle label (add to `Postie/Localizable.xcstrings`), Swift Testing. Match the nearest example: `showsDockBadge` toggle.
- **Security / privacy:** none; no data leaves the device.
- **Performance budget:** toggling must not reload the mailbox or reset selection.
- **Upstream fit:** fork-only; keep the diff small anyway.

## 6. Verification matrix

| AC | Verification | Test / check | Runs in |
|---|---|---|---|
| F01-AC1 | Unit test | new `LightMessagePanelsTests` (default value via suite) | phase gate |
| F01-AC2 | Unit test | hosted `GmailInboxView` per `ConversationListLayoutTests` pattern; assert list/detail `effectiveAppearance` is aqua under forced dark window | phase gate |
| F01-AC3 | Unit test | same host; sidebar view `effectiveAppearance` stays darkAqua | phase gate |
| F01-AC4 | Unit test | `EmailHTMLTests`: `document(_, dark: false)` emits `color-scheme: light` (existing helper); plus AC2 host check | phase gate |
| F01-AC5 | Manual check | system dark, setting on: trigger archive (undo notice) and an error banner; both light | ship |
| F01-AC6 | Manual check | toggle in Settings with a message open; selection and scroll kept | ship |
| F01-AC7 | Manual check | system light: toggle both ways | ship |

Note: `ConversationListLayoutTests/insertedNotification` is a known baseline failure; hosted-UI tests may be flaky in this environment.

## 7. Open questions
- [ ] Does a SwiftUI environment override reach the NSTableView-backed list and avoid leaking to the sidebar? (Adam/Claude, phase 1 spike)
- [ ] Should "dark" quoted-history or inline images get any special treatment? Assumed no. (Adam, before phase 2)

## 8. Decision log
- 2026-12-08 v0.1 — initial draft. Decisions: setting default off; whole panel C; overlays go light; fork-only.
