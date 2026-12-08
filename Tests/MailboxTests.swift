import Testing
@testable import Postie

@Suite("Mailbox folders")
struct MailboxTests {
    private static let systemRawValues = ["Inbox", "Drafts", "Outbox", "Sent", "Archive", "Junk", "Trash"]

    @Test("System raw values are persisted strings and must stay stable")
    func rawValuesAreStableAndRoundTrip() {
        let folders = Mailbox.allCases
        #expect(folders.map(\.rawValue) == Self.systemRawValues)
        for folder in folders { #expect(Mailbox(rawValue: folder.rawValue) == folder) }
    }

    @Test("System folders keep their order")
    func systemFoldersKeepTheirOrder() {
        #expect(Mailbox.allCases == [.inbox, .drafts, .outbox, .sent, .archive, .junk, .trash])
    }
}
