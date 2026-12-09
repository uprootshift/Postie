import Foundation
import Testing
@testable import Postie

@Suite("Move to label rules", .timeLimit(.minutes(1)))
struct MoveToLabelTests {
    static let sortIDs: Set<String> = ["L_msg", "L_svc", "L_com", "L_note"]

    static func message(_ id: String, _ labels: Set<String>) -> GmailMessage {
        GmailMessage(id: id, senderName: "Sender", senderEmail: "sender@example.com", recipient: "me@example.com",
                     cc: "", date: Date(timeIntervalSince1970: 1_700_000_000), snippet: "", body: "", labelIDs: labels)
    }

    static func thread(_ messages: [GmailMessage]) -> GmailConversation {
        GmailConversation(id: "t", subject: "Subject", messages: messages)
    }

    static func labels(_ conversation: GmailConversation, _ id: String) -> Set<String>? {
        conversation.messages.first { $0.id == id }?.labelIDs
    }

    @Test("A sort-label move files received mail, clears the old folder, and leaves SENT and drafts alone")
    func moveToSortLabelRules() {
        let thread = Self.thread([
            Self.message("read", ["INBOX", "L_note", "STARRED"]),
            Self.message("unread", ["INBOX", "UNREAD", "L_com"]),
            Self.message("sent", ["SENT", "L_svc", "L_note"]),
            Self.message("draft", ["DRAFT", "L_svc"])
        ])
        let moved = thread.moved(to: "L_msg", sortIDs: Self.sortIDs, fromSent: false)
        #expect(Self.labels(moved, "read") == ["L_msg", "STARRED"])
        #expect(Self.labels(moved, "unread") == ["L_msg"])
        #expect(Self.labels(moved, "sent") == ["SENT"])
        #expect(Self.labels(moved, "draft") == ["DRAFT", "L_svc"])

        let changes = thread.moveChanges(to: "L_msg", sortIDs: Self.sortIDs, fromSent: false)
        #expect(changes.map(\.messageID) == ["read", "unread", "sent"])
        let unread = changes[1]
        #expect(unread.add == ["L_msg"])
        #expect(unread.remove == ["INBOX", "UNREAD", "L_com"])
    }

    @Test("Moving to Inbox removes every sort label", arguments: [
        ["L_msg"], ["L_svc", "L_note"], ["L_msg", "L_svc", "L_com", "L_note"]
    ] as [Set<String>])
    func moveToInboxRemovesEverySortLabel(carried: Set<String>) {
        let thread = Self.thread([
            Self.message("received", carried.union(["UNREAD", "STARRED"])),
            Self.message("sent", carried.union(["SENT"])),
            Self.message("draft", ["DRAFT"])
        ])
        let moved = thread.moved(to: "INBOX", sortIDs: Self.sortIDs, fromSent: false)
        #expect(Self.labels(moved, "received") == ["INBOX", "STARRED"])
        #expect(Self.labels(moved, "sent") == ["SENT"])
        #expect(Self.labels(moved, "draft") == ["DRAFT"])
    }

    @Test("A move from Sent changes only the sent messages and marks nothing read")
    func moveFromSentTouchesOnlySent() {
        let thread = Self.thread([
            Self.message("sent1", ["SENT", "INBOX", "L_note"]),
            Self.message("received", ["INBOX", "UNREAD"]),
            Self.message("sent2", ["SENT", "L_svc"])
        ])
        let moved = thread.moved(to: "L_msg", sortIDs: Self.sortIDs, fromSent: true)
        #expect(Self.labels(moved, "sent1") == ["SENT", "L_msg"])
        #expect(Self.labels(moved, "sent2") == ["SENT", "L_msg"])
        #expect(Self.labels(moved, "received") == ["INBOX", "UNREAD"])
        let changes = thread.moveChanges(to: "L_msg", sortIDs: Self.sortIDs, fromSent: true)
        #expect(changes.map(\.messageID) == ["sent1", "sent2"])
    }
}

@Suite("Move to label options", .timeLimit(.minutes(1)))
struct MoveToLabelOptionsTests {
    static let allLabels: [String: String] = ["messages": "L_msg", "services": "L_svc", "community": "L_com", "notes": "L_note"]
    static let allPinned = ["Messages", "Services", "Community", "Notes"]

    static func titles(_ rows: [MoveToLabelOptions.Row]) -> [String] { rows.map(\.title) }

    @Test("Every option is listed, in order, with its letter")
    func optionsListed() {
        let rows = MoveToLabelOptions.rows(openFolder: .sent, searchScope: nil, pinned: Self.allPinned, accountLabels: [Self.allLabels])
        #expect(Self.titles(rows) == ["Inbox", "Messages", "Services", "Community", "Notes"])
        #expect(rows.map(\.letter) == ["i", "m", "s", "c", "n"])
    }

    @Test("An unpinned label, a label one account lacks, and the open folder are left out")
    func unavailableAndOwnFolderOmitted() {
        var lacking = Self.allLabels
        lacking["services"] = nil
        let rows = MoveToLabelOptions.rows(openFolder: .label("Community"), searchScope: nil,
                                           pinned: ["Messages", "Services", "Community"],
                                           accountLabels: [Self.allLabels, lacking])
        #expect(Self.titles(rows) == ["Inbox", "Messages"])
        #expect(rows.map(\.letter) == ["i", "m"])
    }

    @Test("The open folder's row is hidden in Inbox and kept for an all-mail search")
    func inboxHiddenInInbox() {
        let rows = MoveToLabelOptions.rows(openFolder: .inbox, searchScope: nil, pinned: Self.allPinned, accountLabels: [Self.allLabels])
        #expect(Self.titles(rows) == ["Messages", "Services", "Community", "Notes"])
        let inFolderSearch = MoveToLabelOptions.rows(openFolder: .inbox, searchScope: .folder, pinned: Self.allPinned, accountLabels: [Self.allLabels])
        #expect(Self.titles(inFolderSearch) == ["Messages", "Services", "Community", "Notes"])
    }

    @Test("An account whose labels could not be loaded offers no sort labels")
    func unloadableAccount() {
        let rows = MoveToLabelOptions.rows(openFolder: .sent, searchScope: nil, pinned: Self.allPinned, accountLabels: [Self.allLabels, nil])
        #expect(Self.titles(rows) == ["Inbox"])
    }

    @Test("A search over all mail shows every row, including the open folder's")
    func allMailSearchShowsEveryRow() {
        for folder in [Mailbox.inbox, .label("Notes")] {
            let rows = MoveToLabelOptions.rows(openFolder: folder, searchScope: .allMail, pinned: Self.allPinned, accountLabels: [Self.allLabels])
            #expect(Self.titles(rows) == ["Inbox", "Messages", "Services", "Community", "Notes"])
        }
        let limited = MoveToLabelOptions.rows(openFolder: .label("Notes"), searchScope: .folder, pinned: Self.allPinned, accountLabels: [Self.allLabels])
        #expect(Self.titles(limited) == ["Inbox", "Messages", "Services", "Community"])
    }
}
