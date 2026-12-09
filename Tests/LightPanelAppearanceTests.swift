import AppKit
import SwiftUI
import Testing
@testable import Postie

@Suite("Light message panels", .serialized, .timeLimit(.minutes(1)))
@MainActor
struct LightPanelAppearanceTests {
    private struct Panels {
        let sidebar: NSView
        let list: NSView
        let detail: NSView
    }

    /// Hosts the mailbox in a dark window and returns the three panels' views.
    private func show(lightPanels: Bool?, _ body: (Panels) throws -> Void) async throws {
        let hub = try await SelectionRegressionMail().makeHub()
        let suiteName = "LightPanelAppearanceTests.\(UUID().uuidString)"
        let preferences = try #require(UserDefaults(suiteName: suiteName))
        defer { preferences.removePersistentDomain(forName: suiteName) }
        if let lightPanels { preferences.set(lightPanels, forKey: SettingsKey.lightMessagePanels) }
        let host = NSHostingView(rootView: GmailInboxView(hub: hub).defaultAppStorage(preferences))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 600),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        defer { window.close() }
        window.orderFront(nil)
        for _ in 0..<50 {
            host.layoutSubtreeIfNeeded()
            await Task.yield()
        }
        let split = try #require(findSplitView(in: host))
        let items = split.arrangedSubviews
        try #require(items.count == 3)
        let panels = Panels(sidebar: items[0], list: items[1], detail: items[2])
        #expect(contains(panels.sidebar, typeNamed: "<Mailbox>"))
        #expect(contains(panels.list, typeNamed: "<ConversationKey>"))
        try body(panels)
    }

    private func findSplitView(in view: NSView) -> NSSplitView? {
        if let split = view as? NSSplitView, split.arrangedSubviews.count == 3 { return split }
        return view.subviews.lazy.compactMap { findSplitView(in: $0) }.first
    }

    private func contains(_ view: NSView, typeNamed fragment: String) -> Bool {
        "\(type(of: view))".contains(fragment) || view.subviews.contains { contains($0, typeNamed: fragment) }
    }

    private func isDark(_ view: NSView) -> Bool {
        view.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    @Test("With no stored value the list and detail follow the dark window")
    func defaultFollowsSystem() async throws {
        try await show(lightPanels: nil) { panels in
            #expect(isDark(panels.list))
            #expect(isDark(panels.detail))
            #expect(isDark(panels.sidebar))
        }
    }

    @Test("With the setting on the list and detail are light in a dark window")
    func panelsAreLight() async throws {
        try await show(lightPanels: true) { panels in
            #expect(!isDark(panels.list))
            #expect(!isDark(panels.detail))
        }
    }

    @Test("With the setting on the sidebar stays dark in a dark window")
    func sidebarStaysSystem() async throws {
        try await show(lightPanels: true) { panels in
            #expect(isDark(panels.sidebar))
        }
    }

    /// Hosts a stand-in for the composer in a dark window with `ComposerAppearance` applied.
    private func composerWindow(isOn: Bool) async -> (NSWindow, NSView) {
        let host = NSHostingView(rootView: Text("Composer").modifier(ComposerAppearance(isOn: isOn)))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        window.orderFront(nil)
        for _ in 0..<20 {
            host.layoutSubtreeIfNeeded()
            await Task.yield()
        }
        return (window, host)
    }

    @Test("With the setting on the composer window is light in a dark system")
    func composerIsLight() async {
        let (window, host) = await composerWindow(isOn: true)
        defer { window.close() }
        #expect(!isDark(host))
    }

    @Test("With the setting off the composer window follows the dark system")
    func composerFollowsSystemWhenOff() async {
        let (window, host) = await composerWindow(isOn: false)
        defer { window.close() }
        #expect(isDark(host))
    }

    /// Hosts an HTML message body in a dark window inside the same modifier the detail column uses.
    private func htmlBody(isOn: Bool) async throws -> (NSWindow, EmailWebView) {
        let view = HTMLMessageBody(html: "<p>Hello</p>", plainText: "Hello").modifier(LightPanelAppearance(isOn: isOn))
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        window.orderFront(nil)
        for _ in 0..<20 {
            host.layoutSubtreeIfNeeded()
            await Task.yield()
        }
        return (window, try #require(findWebView(in: host)))
    }

    private func findWebView(in view: NSView) -> EmailWebView? {
        if let web = view as? EmailWebView { return web }
        return view.subviews.lazy.compactMap { findWebView(in: $0) }.first
    }

    @Test("With the setting on an HTML body renders as a light document")
    func htmlBodyIsLight() async throws {
        let (window, web) = try await htmlBody(isOn: true)
        defer { window.close() }
        #expect(web.appearance?.name == .aqua)
        let coordinator = try #require(web.navigationDelegate as? EmailHTMLWebView.Coordinator)
        #expect(coordinator.dark == false)
    }

    @Test("With the setting off an HTML body follows the dark window")
    func htmlBodyFollowsSystemWhenOff() async throws {
        let (window, web) = try await htmlBody(isOn: false)
        defer { window.close() }
        #expect(web.appearance?.name == .darkAqua)
        let coordinator = try #require(web.navigationDelegate as? EmailHTMLWebView.Coordinator)
        #expect(coordinator.dark == true)
    }

    private func findOutline(in view: NSView) -> NSOutlineView? {
        if let outline = view as? NSOutlineView, outline.numberOfRows > 0 { return outline }
        return view.subviews.lazy.compactMap { findOutline(in: $0) }.first
    }

    private func settle(_ host: NSView) async {
        for _ in 0..<30 {
            host.layoutSubtreeIfNeeded()
            await Task.yield()
        }
    }

    @Test("Toggling the setting restyles at once and keeps the selection, with no refresh")
    func toggleKeepsSelection() async throws {
        let hub = try await SelectionRegressionMail().makeHub()
        let suiteName = "LightPanelAppearanceTests.\(UUID().uuidString)"
        let preferences = try #require(UserDefaults(suiteName: suiteName))
        defer { preferences.removePersistentDomain(forName: suiteName) }
        let host = NSHostingView(rootView: GmailInboxView(hub: hub).defaultAppStorage(preferences))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 600),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        defer { window.close() }
        window.orderFront(nil)
        await settle(host)

        let outline = try #require(findOutline(in: host))
        outline.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        outline.delegate?.outlineViewSelectionDidChange?(Notification(name: NSOutlineView.selectionDidChangeNotification, object: outline))
        await settle(host)
        let selectedRow = outline.selectedRow
        #expect(selectedRow == 0)
        let version = hub.mailboxVersion

        for isOn in [true, false] {
            preferences.set(isOn, forKey: SettingsKey.lightMessagePanels)
            await settle(host)
            let split = try #require(findSplitView(in: host))
            #expect(isDark(split.arrangedSubviews[1]) == !isOn)
            #expect(isDark(split.arrangedSubviews[2]) == !isOn)
            #expect(isDark(split.arrangedSubviews[0]))
            #expect(try #require(findOutline(in: host)) === outline)
            #expect(outline.selectedRow == selectedRow)
            #expect(hub.mailboxVersion == version)
            #expect(!hub.isLoadingMailbox)
        }
    }
}
