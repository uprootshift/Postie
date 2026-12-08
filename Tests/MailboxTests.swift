import Testing
@testable import Postie

@Suite("Mailbox folders")
struct MailboxTests {
    private static let systemRawValues = ["Inbox", "Drafts", "Outbox", "Sent", "Archive", "Junk", "Trash"]

    @Test("System raw values are persisted strings and must stay stable")
    func rawValuesAreStableAndRoundTrip() {
        let folders = Mailbox.system
        #expect(folders.map(\.rawValue) == Self.systemRawValues)
        for folder in folders { #expect(Mailbox(rawValue: folder.rawValue) == folder) }
        #expect(Mailbox.label("Notes").rawValue == "label:Notes")
        #expect(Mailbox(rawValue: "label:Notes") == .label("Notes"))
        #expect(Mailbox(rawValue: "label:Projects/Notes") == .label("Projects/Notes"))
        #expect(Mailbox(rawValue: "label:") == nil)
        #expect(Mailbox(rawValue: "Nonsense") == nil)
    }

    @Test("System folders keep their order")
    func systemFoldersKeepTheirOrder() {
        #expect(Mailbox.system == [.inbox, .drafts, .outbox, .sent, .archive, .junk, .trash])
    }

    @Test("Label folders use the label name as title and a fitting outline symbol")
    func labelTitlesAndSymbols() {
        #expect(Mailbox.label("Projects/Notes").title == "Projects/Notes")
        #expect(Mailbox.label("Messages").symbol == "bubble.left.and.bubble.right")
        #expect(Mailbox.label("services").symbol == "wrench.and.screwdriver")
        #expect(Mailbox.label("COMMUNITY").symbol == "person.2")
        #expect(Mailbox.label("Notes").symbol == "note.text")
        #expect(Mailbox.label("Receipts").symbol == "tag")
    }
}
