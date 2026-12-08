import SwiftUI
import Testing
@testable import Postie

@Suite("Sidebar folder list")
@MainActor
struct MailboxFoldersTests {
    @Test("With no stored pins the folders are the system ones then the four labels, with ⌘8 and ⌘9 for the first two labels")
    func defaultOrderAndShortcuts() throws {
        let folders = Mailbox.folders(pinned: try #require(PinnedLabels(rawValue: "")))
        #expect(folders.map(\.title) == ["Inbox", "Drafts", "Outbox", "Sent", "Archive", "Junk", "Trash",
                                         "Messages", "Services", "Community", "Notes"])
        #expect(folders.map(\.symbol).suffix(4) == ["bubble.left.and.bubble.right", "wrench.and.screwdriver", "person.2", "note.text"])
        let digits = folders.indices.map { MailCommands.shortcut(forMailboxAt: $0)?.key.character }
        #expect(digits == ["1", "2", "3", "4", "5", "6", "7", "8", "9", nil, nil])
        #expect(folders.indices.allSatisfy { MailCommands.shortcut(forMailboxAt: $0).map { $0.modifiers == .command } ?? true })
    }
}
