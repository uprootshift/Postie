# F01: Light message panels

- **Status:** SHIPPED
- **Version:** v0.4
- **Owner:** Adam Morris
- **Branch:** feature/F01-light-message-panels
- **Related:** fork-only (no upstream PR). Behaviour reference: Airmail (dark sidebar, light list and message, light toolbar).

## 1. Problem and outcome
- **User story:** As a Postie user on a dark-mode Mac, I want the message list and the message to always look light so that mail (especially HTML mail designed for white backgrounds) reads as its sender intended, while the folder sidebar stays with the system appearance.
- **Why now:** Personal preference for the fork.
- **Success looks like:** With the setting on and the system in dark mode, the sidebar is dark; the message list and the message panel are light, and the toolbar stays dark and legible. With the setting off, nothing changes.

Terms: panel A = `MailboxSidebar`, panel B = `ConversationListView`, panel C = `ConversationDetailView` (all in `GmailInboxView`'s `NavigationSplitView`).

## 2. Scope
### In scope
- A General settings toggle "Always show message list and messages in light mode" (string-literal `Toggle` label), stored in UserDefaults, default off.
- When on, panels B and C render with light appearance regardless of system appearance, including everything inside them: rows, search header, notices and banners, status tray (undo/queued cards), headers, calendar cards, attachments, outbox banner and the message body web view.
- When on, the toolbar controls, title and search field stay dark and legible over the light panels (changed from light in the phase 01 fix; see decision log).
- When on, the composer window ("New message", also opened for replies, forwards and drafts) renders light, whatever the system appearance. Added in v0.4.

### Non-goals (explicitly NOT doing)
- Panel A (sidebar) is never forced: it always follows the system appearance. If it conflicts with anything else in this spec, the sidebar wins.
- Settings window: unchanged. The composer's content (text, formatting, signature) is unchanged; only its appearance follows the setting (v0.4).
- Menus, alerts, sheets, popovers, context menus and Quick Look follow the system appearance.
- No "always dark" option, no per-account or per-message choice, no new themes or custom colors.
- No special no-reload path for message bodies (see AC6).

## 3. Acceptance criteria

**F01-AC1: Default off**
- GIVEN no stored value for the setting
- WHEN the main window shows a mailbox with the system in dark mode
- THEN panels B and C and the toolbar follow the system (dark), as today

**F01-AC2: Panels B and C light when on**
- GIVEN the setting is on and the system is dark
- WHEN the main window shows a mailbox
- THEN the list background and row text, and the message panel background and text, use light-mode system colors

**F01-AC3: Sidebar unaffected**
- GIVEN the setting is on and the system is dark
- WHEN the main window shows a mailbox
- THEN the sidebar keeps its dark appearance (background, text, selection)

**F01-AC4: Message body renders light**
- GIVEN the setting is on and the system is dark
- WHEN a message with HTML is opened
- THEN the body has a light background and the document uses `color-scheme: light`

**F01-AC5: Overlays follow the panels**
- GIVEN the setting is on and the system is dark
- WHEN an undo or queued notice (or a banner) appears over panel B or C
- THEN it renders light

**F01-AC6: Live toggle**
- GIVEN the main window is open with a conversation selected
- WHEN the user switches the setting on or off in Settings
- THEN panels B and C and the toolbar change appearance immediately with no restart; the mailbox is not refreshed, and the selection in panel B and the open conversation are kept. Panel B keeps its scroll position (the modifier must keep a stable view structure: no `if isOn` branching that rebuilds the columns). Message bodies may re-render (expanded quoted text may collapse, panel C may return to its top). This is accepted.

**F01-AC7: Light system is a no-op**
- GIVEN the system appearance is light
- WHEN the setting is on or off
- THEN nothing visibly changes

**F01-AC8: Toolbar legible (edge case)**
- GIVEN the setting is on and the system is dark
- WHEN the window is shown with a message list and a selected message
- THEN the toolbar stays dark, and its buttons, title and search field are legible next to the light panels

**F01-AC9: Composer window light (added v0.4)**
- GIVEN the setting is on and the system is dark
- WHEN the user opens a composer window (new message, reply, forward, or an existing draft)
- THEN the window and its fields, toolbar and editor render light; with the setting off, or a light system, nothing changes. Toggling the setting while a composer is open updates it live; no draft text or cursor is lost.

> Note: toolbar parts of the mechanism in section 4 are superseded: the toolbar stays dark (`.toolbarColorScheme(.dark)` + `.toolbarBackground(.visible)`); see the decision log.

## 4. Approach (fit with the existing code)
- **Design:** Add `SettingsKey.lightMessagePanels` (`Postie/Views/SettingsView.swift:3`) and a literal-label `Toggle` in `GeneralSettings` (~line 164, modelled on the `showsDockBadge` toggle). New `LightPanelAppearance: ViewModifier` (`Postie/Views/LightPanelAppearance.swift`, new) taking `isOn`, applied in `GmailInboxView` (`Postie/Views/GmailInboxView.swift:47-63`) to the content column after its `.overlay` (so the status tray is included) and to the detail column; never to the sidebar. `HTMLMessageBody` already reads `\.colorScheme` (line 8) and sets the web view appearance (~line 251), so bodies follow.
- **Mechanism (decided by phase-1 spike, recorded in §8):** try a SwiftUI colour-scheme override on the two columns first. If it doesn't reach the AppKit-backed `List` or the toolbar, or leaks to the sidebar, set `NSAppearance(named: .aqua)` on the AppKit ancestors of the content and detail columns (the arranged subviews of the `NSSplitView`), resetting to `nil` when off; never on the sidebar's ancestor. The toolbar sits at window level: the spike must find a way to make its controls over B and C light without darkening/lightening the sidebar (for example `toolbar` colour-scheme modifiers or per-item appearance). If the toolbar can't be made light without changing the sidebar, stop after phase 1 and report back; Adam decides (ship with a dark toolbar, or not ship). The sidebar stays system regardless.
- **Composer (v0.4):** the `WindowGroup("New message")` content in `Postie/PostieApp.swift:63` gets the same override (colour scheme plus window-level `NSAppearance(.aqua)` when on, nil when off), reading the same `@AppStorage(SettingsKey.lightMessagePanels)`. The composer is a separate window, so the whole window can be forced (no sidebar to protect); reuse `LightPanelAppearance` or a small window-appearance variant of it. Its web/rich-text editor, if any, must follow.
- **Impacted code:** `Postie/Views/SettingsView.swift`, `Postie/Views/GmailInboxView.swift`, `Postie/Views/LightPanelAppearance.swift` (new), `Postie/PostieApp.swift` (composer), possibly `Postie/Views/NativeListRowSizing.swift` and `Postie/Views/HTMLMessageBody.swift`; `Postie/Localizable.xcstrings` (Xcode adds the toggle label).
- **Data / contracts:** one Bool in UserDefaults, `lightMessagePanels`, default false. No migration.
- **Dependencies:** none.
- **Alternatives considered:** whole-window `preferredColorScheme(.light)`: rejected, sidebar must follow the system. Always-on: rejected by the user. A no-reload web view update via JavaScript: rejected, re-render is acceptable.

## 5. Norms and safeguards
- **Conventions:** `SettingsKey` constants, `@AppStorage`, Swift Testing, literal `Toggle` label like `showsDockBadge`. Add `accessibilityIdentifier("mailboxSidebar")` and `("conversationDetail")` beside the existing `"conversationList"` (`ConversationListView.swift:82`) for tests.
- **Security / privacy:** none.
- **Performance budget:** toggling must not trigger `hub.refresh()` or reset selection.
- **Upstream fit:** fork-only; keep the diff small.

## 6. Verification matrix
Priority rule: the sidebar staying with the system outranks a green test. A hosted-UI test that fails only because of the environment does not block the gate if the manual check passes.

Hosted tests go in a new `@Suite(.serialized, .timeLimit(.minutes(1)))` file (new `LightPanelAppearanceTests`). Reuse the setup from `ConversationListLayoutTests` (`SelectionRegressionMail().makeHub()`, `.defaultAppStorage(suite)`, `NSHostingView` in an `NSWindow`) with `window.appearance = NSAppearance(named: .darkAqua)`; no text-size wait loop. The assertion style (`effectiveAppearance` vs a rendered-colour check) is chosen after the spike.

| AC | Verification | Test / check | Runs in |
|---|---|---|---|
| F01-AC1 | Hosted test | empty suite: list, detail follow the dark window | phase gate |
| F01-AC2 | Hosted test + manual | setting on: list and detail light (identifier lookup) | phase gate, ship |
| F01-AC3 | Hosted test + manual | setting on: sidebar (`mailboxSidebar`) still dark | phase gate, ship |
| F01-AC4 | Hosted test + manual | open HTML message: web view `appearance` is aqua; newsletter shows white background | phase gate, ship |
| F01-AC5 | Manual check | harness steps below | ship |
| F01-AC6 | Manual check | harness steps below | ship |
| F01-AC7 | Manual check | system Light, toggle both ways: no visible change | ship |
| F01-AC8 | Manual check | spike and ship: toolbar stays dark; buttons, title, search legible | spike, ship |
| F01-AC9 | Hosted test + manual | composer content's effective appearance is aqua with setting on in a dark window, system otherwise; manual: new message, reply, draft, live toggle with a composer open | phase gate, ship |

Manual steps (no mailbox needed): launch a Debug build with `-PostieSelectionRegression`, set system appearance to Dark, enable the setting in Settings > General. (1) Sidebar dark, list and message light, toolbar legible. (2) Archive the first row with ⌃⌘A: the undo card over the list has a light background and dark text. (3) With a thread open, toggle the setting off and on: appearance changes at once, selection and open thread are kept. (4) Switch system to Light and toggle: no change.

Test notes (from critique round 2): `SelectionRegressionMail` has no HTML message; the AC4 test inserts one via `insertConversation` with an `htmlBody`, and the newsletter manual check needs a real account. Add an automated AC6 check (selection and `mailboxVersion` unchanged after a toggle) and a banner step to the manual checks. Turn the setting off after manual testing. Name the `@AppStorage` property in `GmailInboxView`.

## 7. Open questions
- [x] Toolbar lightening: dropped. Adam chose a dark toolbar (phase 01).
- [ ] Does a SwiftUI override reach the NSTableView-backed list, or is the AppKit appearance route needed? (spike)

## 8. Decision log
- 2026-12-09 v0.4: Adam: the composer window must also be light when the setting is on (it opened in the system appearance). Removed the composer non-goal, added AC9 and phase 05.
- 2026-12-08 v0.1: initial draft. Setting default off; whole panel C; overlays light; fork-only.
- 2026-12-08 v0.2: after critique round 1. Toolbar goes light too (as Airmail). Message bodies may re-render on toggle. Sidebar staying system outranks test success. Added AC8, helper `ViewModifier`, new test suite, manual harness steps, non-goal for menus/alerts/popovers.
- 2026-12-08 v0.3: critique round 2 was READY WITH CAVEATS; Adam waived further critique and APPROVED. Caveats folded in: stable view structure, stop-after-phase-1 if toolbar can't go light, test notes.
- 2026-12-08 phase 01 spike: mechanism decided. A SwiftUI `.environment(\.colorScheme, .light)` on the columns does NOT change the AppKit appearance of the NSTableView-backed list (`panelsAreLight` stayed red). Chosen: `NSAppearance(named: .aqua)` set on the `NSSplitView` item that contains each of columns B and C (via an anchor `NSViewRepresentable` in `LightPanelAppearance`, nil when off), plus the SwiftUI colour-scheme override so SwiftUI content and `HTMLMessageBody` (reads `\.colorScheme`) agree. The sidebar never gets the modifier; mutation check (modifier on sidebar) turns `sidebarStaysSystem` red.
- 2026-12-08 phase 01 manual check (Adam): v0.3 is wrong on two points. (1) With NSAppearance(.aqua) on the B and C split items, the sidebar turns a lighter grey instead of keeping the dark-mode grey. (2) The toolbar/title area over the list ("Inbox" and icons) is unreadable, and Adam wants it to STAY dark-mode dark grey, not light; same for the header and toolbar over the message pane. This reverses the v0.2 decision that the toolbar goes light: AC8 and the toolbar goal now mean "toolbar and title areas stay dark and legible"; only the list and message surfaces below them are light. Spec needs a v0.4 edit (AC8, §2 in-scope, §4 mechanism) before phase 02.
- 2026-12-08 phase 01 fix (screenshots, Debug build, system Dark): final mechanism = `NSAppearance(.aqua)` on the B and C split items + SwiftUI light override + a `windowBackgroundColor` background declared INSIDE the override (the list's status footer has no background of its own; outside the override it resolved dark). The sidebar's glass turned grey from the light neighbours, so when on it gets `.scrollContentBackground(.hidden)` + a solid `windowBackgroundColor`. The toolbar stays dark: `.toolbarColorScheme(.dark, for: .windowToolbar)` + `.toolbarBackground(.visible, for: .windowToolbar)` when on. Applying aqua to inner views instead of the wrapper left the toolbar light and the footer dark. Off state compared against a baseline screenshot: unchanged. AC8 now means the toolbar stays dark and legible.
- 2026-12-09: phase 02 (light-toolbar) removed at Adam's request. AC8 (toolbar stays dark and legible) was delivered and manually verified in phase 01.

## Shipped
Local-only (fork, no upstream PR). With the Settings > General setting on, the message list, message body and composer window render light on a dark-mode Mac; the sidebar and toolbar stay dark. Off (default) changes nothing. Toggling is live and keeps selection and open thread.

| AC | Verified by |
|---|---|
| AC1 | LightPanelAppearanceTests.defaultFollowsSystem |
| AC2 | LightPanelAppearanceTests.panelsAreLight |
| AC3 | LightPanelAppearanceTests.sidebarStaysSystem |
| AC4 | htmlBodyIsLight, htmlBodyFollowsSystemWhenOff |
| AC5 | Manual (confirmed by Adam, phase 03) |
| AC6 | toggleKeepsSelection; scroll position manual |
| AC7 | Manual (confirmed by Adam, phase 04) |
| AC8 | Manual: toolbar stays dark and legible |
| AC9 | Stand-in hosted test + manual (header fix ae3241d is manual-only) |

Manual checks were confirmed by Adam during phases 01, 03, 04 and 05.
