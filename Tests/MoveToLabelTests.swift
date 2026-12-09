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

extension MoveToLabelTests {
    static func thread(_ id: String, _ messageLabels: [Set<String>], subject: String = "Subject") -> GmailConversation {
        GmailConversation(id: id, subject: subject, messages: messageLabels.enumerated().map { index, labels in
            GmailMessage(id: "\(id)-\(index)", senderName: "Sender", senderEmail: "s@example.com", recipient: "me@example.com",
                         cc: "", date: Date(timeIntervalSince1970: 100 + Double(index)), snippet: "", body: "", labelIDs: labels)
        })
    }

    static func key(_ id: String, account: String = "a") -> ConversationKey { ConversationKey(accountID: account, threadID: id) }

    @Test("v applies only to a movable thread in a folder that allows it")
    @MainActor
    func canMoveRules() async {
        let sentOnly = Self.thread("sent-only", [["SENT"]])
        let draftOnly = Self.thread("draft-only", [["DRAFT", "INBOX"]])
        let received = Self.thread("received", [["INBOX"]])
        let api = HubAPI([received, sentOnly, draftOnly, Self.thread("trashed", [["TRASH", "INBOX"]], subject: "match")],
                         folders: [.trash: [received], .junk: [received], .drafts: [received], .outbox: [received],
                                   .sent: [sentOnly, received, draftOnly], .archive: [received]])
        let hub = await MailHubTests().makeHub(["a": api])

        #expect(hub.canMove(nil) == false)
        #expect(hub.canMove(Self.key("received")))
        #expect(hub.canMove(Self.key("sent-only")) == false)   // nothing received in Inbox
        #expect(hub.canMove(Self.key("draft-only")) == false)  // drafts are never modified

        for folder in [Mailbox.trash, .junk, .drafts, .outbox] {
            hub.changeMailbox(folder)
            await hub.refresh()
            #expect(hub.canMove(Self.key("received")) == false, "\(folder.title)")
        }

        hub.changeMailbox(.archive)
        await hub.refresh()
        #expect(hub.canMove(Self.key("received")))

        hub.changeMailbox(.sent)
        await hub.refresh()
        #expect(hub.canMove(Self.key("sent-only")))            // sent message exists
        #expect(hub.canMove(Self.key("received")) == false)    // no sent message
        #expect(hub.canMove(Self.key("draft-only")) == false)
    }

    @Test("Search results carrying TRASH or SPAM cannot be moved; others can")
    @MainActor
    func canMoveSearchResults() async {
        let api = HubAPI([Self.thread("ok", [["INBOX"]], subject: "match"),
                          Self.thread("trashed", [["TRASH"]], subject: "match"),
                          Self.thread("spam", [["SPAM"]], subject: "match")])
        let hub = await MailHubTests().makeHub(["a": api])
        hub.setSearch("match", scope: .allMail)
        await hub.performSearch()
        #expect(hub.canMove(Self.key("ok")))
        #expect(hub.canMove(Self.key("trashed")) == false)
        #expect(hub.canMove(Self.key("spam")) == false)
    }

    @Test("Rows come from each selected thread's own account, and only the movable threads count")
    @MainActor
    func hubRowsPerAccount() async {
        let a = HubAPI([Self.thread("a1", [["INBOX"]])],
                       labelMap: ["messages": "A_msg", "services": "A_svc", "community": "A_com", "notes": "A_note"])
        let b = HubAPI([Self.thread("b1", [["INBOX"]]), Self.thread("b2", [["SENT"]])],
                       labelMap: ["messages": "B_msg", "community": "B_com", "notes": "B_note"])
        let hub = await MailHubTests().makeHub(["a": a, "b": b])
        let all = ["Messages", "Services", "Community", "Notes"]

        #expect(await hub.moveOptions(for: [Self.key("a1"), Self.key("b1", account: "b")]).map(\.title) == ["Messages", "Community", "Notes"])
        #expect(await hub.moveOptions(for: [Self.key("a1")]).map(\.title) == all)
        // b2 has nothing to move from Inbox, so it does not restrict the rows.
        #expect(await hub.moveOptions(for: [Self.key("a1"), Self.key("b2", account: "b")]).map(\.title) == all)
        #expect(await hub.moveOptions(for: [Self.key("b2", account: "b")]).isEmpty)
        #expect(await hub.moveOptions(for: []).isEmpty)
    }

    @Test("Inbox is offered outside Inbox, and an account with no sort labels offers only Inbox")
    @MainActor
    func hubRowsInboxFromArchive() async {
        let hub = await MailHubTests().makeHub(["a": HubAPI([], folders: [.archive: [Self.thread("t", [["INBOX"]])]], labelMap: [:])])
        hub.changeMailbox(.archive)
        await hub.refresh()
        #expect(await hub.moveOptions(for: [Self.key("t")]).map(\.title) == ["Inbox"])
    }

    @Test("A local draft cannot be moved")
    @MainActor
    func canMoveLocalDraft() async throws {
        let hub = await MailHubTests().makeHub(["a": HubAPI([])])
        try await hub.saveLocalDraft(ComposeDraft(id: "d1", recipient: "x@example.com", subject: "Hi", body: "Text", accountID: "a"))
        hub.changeMailbox(.drafts)
        await hub.refresh()
        #expect(hub.canMove(Self.key("local-draft:d1")) == false)
    }
}

extension MoveToLabelTests {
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

extension MoveToLabelTests {
    static func at(_ id: String, _ seconds: Double, _ messageLabels: [Set<String>]) -> GmailConversation {
        GmailConversation(id: id, subject: "Subject \(id)", messages: messageLabels.enumerated().map { index, labels in
            GmailMessage(id: "\(id)-\(index)", senderName: "Sender", senderEmail: "s@example.com", recipient: "me@example.com",
                         cc: "", date: Date(timeIntervalSince1970: seconds + Double(index)), snippet: "", body: "", labelIDs: labels)
        })
    }

    @Test("Moving to a sort label sends one change, leaves the Inbox and selection follows the next row")
    @MainActor
    func moveToSortLabelLeavesInbox() async throws {
        let first = Self.at("first", 300, [["INBOX", "UNREAD", "L_note"], ["SENT", "L_svc"], ["DRAFT"]])
        let second = Self.at("second", 200, [["INBOX"]])
        let api = ControlledRemovalAPI([first, second])
        let hub = await MailHubTests().makeHub(["a": api])
        let model = InboxModel(hub: hub)
        model.reconcileSelection()
        await model.openSelection()
        let operation = model.move([Self.key("first")], to: "Messages")
        await operation.value

        try #require(api.modifyCalls.count == 2)
        #expect(api.modifyCalls[0].ids == ["first-0"])
        #expect(api.modifyCalls[0].add == ["L_msg"])
        #expect(api.modifyCalls[0].remove == ["INBOX", "L_note", "UNREAD"])
        #expect(api.modifyCalls[1].ids == ["first-1"])
        #expect(api.modifyCalls[1].add.isEmpty)
        #expect(api.modifyCalls[1].remove == ["L_svc"])
        #expect(hub.conversationKeys.map(\.threadID) == ["second"])
        #expect(model.selectedID?.threadID == "second")
    }

    @Test("Moving to Inbox from a label folder leaves that folder")
    @MainActor
    func moveToInboxLeavesLabelFolder() async throws {
        let thread = Self.at("t", 300, [["L_note", "L_svc"], ["SENT", "L_note"]])
        let other = Self.at("o", 200, [["L_note"]])
        let api = HubAPI([], labelled: ["Notes": [thread, other]], labelMap: Self.allLabels)
        let hub = await MailHubTests().makeHub(["a": api])
        hub.changeMailbox(.label("Notes"))
        await hub.refresh()
        #expect(hub.conversationKeys.map(\.threadID) == ["t", "o"])
        let accepted = await hub.move(Self.key("t"), to: "Inbox")
        #expect(accepted)
        let calls = await api.modifyCalls
        try #require(calls.count == 2)
        #expect(calls[0].ids == ["t-0"] && calls[0].add == ["INBOX"] && calls[0].remove == ["L_note", "L_svc"])
        #expect(calls[1].ids == ["t-1"] && calls[1].add.isEmpty && calls[1].remove == ["L_note"])
        #expect(hub.conversationKeys.map(\.threadID) == ["o"])
    }

    @Test("A move from Sent sends only the sent messages and the thread stays")
    @MainActor
    func moveFromSentStaysInSent() async throws {
        let thread = Self.at("t", 300, [["SENT", "INBOX"], ["INBOX", "UNREAD"], ["SENT"]])
        let sentAPI = HubAPI([], folders: [.sent: [thread]], labelMap: Self.allLabels)
        let hub = await MailHubTests().makeHub(["a": sentAPI])
        hub.changeMailbox(.sent)
        await hub.refresh()
        #expect(await hub.move(Self.key("t"), to: "Messages"))
        let calls = await sentAPI.modifyCalls
        try #require(calls.count == 1)
        #expect(calls[0].ids == ["t-0", "t-2"])
        #expect(calls[0].add == ["L_msg"])
        #expect(hub.conversationKeys.map(\.threadID) == ["t"])
        let labels = try #require(hub.conversation(for: Self.key("t"))).messages.map(\.labelIDs)
        #expect(labels == [["SENT", "L_msg"], ["INBOX", "UNREAD"], ["SENT", "L_msg"]])
    }

    @Test("In Archive and in search results the thread stays, marked read, and selection is unchanged")
    @MainActor
    func staysInFolderAndSearch() async throws {
        let archived = Self.at("arch", 300, [["UNREAD"]])
        let hit = Self.at("hit", 200, [["INBOX", "UNREAD"]])
        let api = HubAPI([hit], folders: [.archive: [archived]], labelMap: Self.allLabels)
        let hub = await MailHubTests().makeHub(["a": api])
        let model = InboxModel(hub: hub)
        hub.changeMailbox(.archive)
        await hub.refresh()
        model.select(Self.key("arch"))
        await model.move([Self.key("arch")], to: "Notes").value
        #expect(hub.conversationKeys.map(\.threadID) == ["arch"])
        #expect(model.selectedID == Self.key("arch"))
        #expect(hub.conversation(for: Self.key("arch"))?.labelIDs == ["L_note"])

        hub.changeMailbox(.inbox)
        hub.setSearch("Subject hit", scope: .allMail)
        await hub.performSearch()
        model.select(Self.key("hit"))
        await model.move([Self.key("hit")], to: "Notes").value
        #expect(hub.conversationKeys.map(\.threadID) == ["hit"])
        #expect(model.selectedID == Self.key("hit"))
        #expect(hub.conversation(for: Self.key("hit"))?.labelIDs == ["L_note"])
    }
}

extension MoveToLabelTests {
    @Test("Several threads moved out of the Inbox leave it and selection follows the next row")
    @MainActor
    func multiSelectLeavesFolder() async throws {
        let threads = [Self.at("t1", 400, [["INBOX"]]), Self.at("t2", 300, [["INBOX"]]),
                       Self.at("t3", 200, [["INBOX"]]), Self.at("t4", 100, [["INBOX"]])]
        let api = ControlledRemovalAPI(threads)
        let hub = await MailHubTests().makeHub(["a": api])
        let model = InboxModel(hub: hub)
        model.reconcileSelection()
        model.updateFromList([Self.key("t2"), Self.key("t3")])
        #expect(model.selectedIDs == [Self.key("t2"), Self.key("t3")])
        await model.move(model.selectedIDs, to: "Messages").value

        #expect(api.modifyCalls.count == 2)
        #expect(hub.conversationKeys.map(\.threadID) == ["t1", "t4"])
        #expect(model.selectedID?.threadID == "t4")
    }

    @Test("Each movable thread is modified in its own account; an unmovable search hit is left alone")
    @MainActor
    func multiAccountSomeUnmovable() async throws {
        let a = HubAPI([Self.at("a1", 400, [["INBOX"]]), Self.at("a2", 300, [["INBOX"]]), Self.at("trashed", 200, [["TRASH"]])],
                       labelMap: ["messages": "A_msg", "services": "A_svc", "community": "A_com", "notes": "A_note"])
        let b = HubAPI([Self.at("b1", 350, [["INBOX"]])],
                       labelMap: ["messages": "B_msg", "services": "B_svc", "community": "B_com", "notes": "B_note"])
        let hub = await MailHubTests().makeHub(["a": a, "b": b])
        let model = InboxModel(hub: hub)
        hub.setSearch("Subject", scope: .allMail)
        await hub.performSearch()
        let keys = [Self.key("a1"), Self.key("a2"), Self.key("b1", account: "b"), Self.key("trashed")]
        #expect(Set(hub.conversationKeys) == Set(keys))
        model.updateFromList(Set(keys))
        await model.move(model.selectedIDs, to: "Messages").value

        let aCalls = await a.modifyCalls
        let bCalls = await b.modifyCalls
        #expect(aCalls.map(\.ids).sorted { $0[0] < $1[0] } == [["a1-0"], ["a2-0"]])
        #expect(aCalls.allSatisfy { $0.add == ["A_msg"] })
        #expect(bCalls.map(\.ids) == [["b1-0"]])
        #expect(bCalls.allSatisfy { $0.add == ["B_msg"] })
        #expect(Set(hub.conversationKeys) == Set(keys))
        #expect(hub.conversation(for: Self.key("a1"))?.labelIDs == ["A_msg"])
        #expect(hub.conversation(for: Self.key("b1", account: "b"))?.labelIDs == ["B_msg"])
        #expect(hub.conversation(for: Self.key("trashed"))?.labelIDs == ["TRASH"])
        #expect(model.selectedIDs == Set(keys))
    }
}

extension MoveToLabelTests {
    @Test("A rejected move brings the thread back with its selection, shows the error and registers no undo")
    @MainActor
    func failureRollsBack() async throws {
        let api = ControlledRemovalAPI([Self.at("first", 300, [["INBOX"]]), Self.at("second", 200, [["INBOX"]])])
        api.rejectsModify = true
        let hub = await MailHubTests().makeHub(["a": api])
        let model = InboxModel(hub: hub)
        model.reconcileSelection()
        await model.openSelection()
        #expect(model.selectedID?.threadID == "first")
        await model.move([Self.key("first")], to: "Messages").value

        #expect(api.modifyCalls.count == 1)
        #expect(hub.conversationKeys.map(\.threadID) == ["first", "second"])
        #expect(model.selectedID?.threadID == "first")
        #expect(!hub.notices.isEmpty)
        #expect(model.removalNotice == nil)
        #expect(hub.conversation(for: Self.key("first"))?.labelIDs == ["INBOX"])
    }
}

extension MoveToLabelTests {
    @Test("If the first call is accepted and the second rejected, the thread returns and the first call is left for sync")
    @MainActor
    func secondCallFailureIsLeftForSync() async throws {
        let first = Self.at("first", 300, [["INBOX", "UNREAD"], ["SENT", "L_svc"]])
        let api = ControlledRemovalAPI([first, Self.at("second", 200, [["INBOX"]])])
        api.rejectsModifyCall = 2
        let hub = await MailHubTests().makeHub(["a": api])
        let model = InboxModel(hub: hub)
        model.reconcileSelection()
        await model.openSelection()
        await model.move([Self.key("first")], to: "Messages").value

        try #require(api.modifyCalls.count == 2)   // the first call is not reverted by a compensating call
        #expect(api.modifyCalls[0].ids == ["first-0"] && api.modifyCalls[1].ids == ["first-1"])
        #expect(hub.conversationKeys.map(\.threadID) == ["first", "second"])
        #expect(model.selectedID?.threadID == "first")
        #expect(!hub.notices.isEmpty)
        #expect(model.removalNotice == nil)
    }
}

extension MoveToLabelTests {
    static let popoverRows = ["Inbox", "Messages", "Services", "Community", "Notes"].map {
        MoveToLabelOptions.Row(title: $0, letter: String($0.lowercased().first!))
    }

    @Test("The first row starts highlighted; arrows move it and wrap; Return and letters choose")
    func keyHandling() {
        var keys = MoveToLabelKeys(rows: Self.popoverRows)
        #expect(keys.highlighted == 0)
        #expect(keys.handle(.down) == .handled)
        #expect(keys.highlighted == 1)
        #expect(keys.handle(.return) == .choose(Self.popoverRows[1]))
        #expect(keys.handle(.up) == .handled)
        #expect(keys.handle(.up) == .handled)
        #expect(keys.highlighted == 4)
        #expect(keys.handle(.down) == .handled)
        #expect(keys.highlighted == 0)
        #expect(keys.handle(.character("c")) == .choose(Self.popoverRows[3]))
        #expect(keys.handle(.character("C")) == .choose(Self.popoverRows[3]))
    }

    @Test("Escape closes without choosing; a letter with no row is ignored and the popover stays")
    func escapeAndUnlistedLetters() {
        var keys = MoveToLabelKeys(rows: Self.popoverRows)
        #expect(keys.handle(.character("x")) == .ignored)
        #expect(keys.highlighted == 0)
        #expect(keys.handle(.escape) == .close)
        var none = MoveToLabelKeys(rows: [])
        #expect(none.handle(.return) == .ignored)
        #expect(none.handle(.down) == .ignored)
    }
}

extension MoveToLabelTests {
    @Test("Undo puts every modified message's Inbox, sort-label and unread state back")
    @MainActor
    func undoRestoresPerMessageState() async throws {
        let mixed = Self.at("mixed", 300, [["INBOX", "UNREAD"], ["INBOX", "L_note"]])
        let plain = Self.at("plain", 200, [["INBOX"]])
        let api = ControlledRemovalAPI([mixed, plain])
        let hub = await MailHubTests().makeHub(["a": api])
        let model = InboxModel(hub: hub)
        model.reconcileSelection()
        await model.move([Self.key("mixed"), Self.key("plain")], to: "Messages").value
        #expect(hub.conversationKeys.isEmpty)

        let notice = try #require(model.removalNotice)
        #expect(notice.count == 2)
        await (try #require(notice.undo())).value
        #expect(notice.isUndone)

        let restored = Dictionary(uniqueKeysWithValues: api.page.conversations.flatMap(\.messages).map { ($0.id, $0.labelIDs) })
        #expect(restored == ["mixed-0": ["INBOX", "UNREAD"], "mixed-1": ["INBOX", "L_note"], "plain-0": ["INBOX"]])
        #expect(Set(hub.conversationKeys.map(\.threadID)) == ["mixed", "plain"])
    }
}

extension MoveToLabelTests {
    @Test("The banner and Undo name for a move")
    @MainActor
    func undoStrings() async throws {
        let hub = await MailHubTests().makeHub(["a": ControlledRemovalAPI([])])
        func operation(_ count: Int) -> MailRemovalUndo {
            MailRemovalUndo(receipts: (0..<count).map {
                MailRemovalReceipt(key: Self.key("t\($0)"), kind: .move(to: "Services"), labels: ["INBOX"])
            }, hub: hub)
        }
        #expect(operation(1).confirmation == "Conversation moved to Services")
        #expect(operation(2).confirmation == "2 conversations moved to Services")
        #expect(operation(2).actionName == "Move")
    }
}

extension MoveToLabelTests {
    @Test("An undo stays alive after its banner is dismissed, since UndoManager does not retain its target")
    @MainActor
    func undoOutlivesBanner() async throws {
        let api = ControlledRemovalAPI([Self.at("t", 300, [["INBOX", "UNREAD"]])])
        let hub = await MailHubTests().makeHub(["a": api])
        let model = InboxModel(hub: hub)
        let undoManager = UndoManager()
        model.undoManager = undoManager
        model.reconcileSelection()
        await model.move([Self.key("t")], to: "Messages").value

        weak var operation = model.removalNotice
        #expect(operation != nil)
        model.dismissRemovalNotice()
        #expect(operation != nil)
        #expect(undoManager.canUndo)
        #expect(undoManager.undoActionName == "Move")
    }
}
