import Foundation
@testable import Postie

/// Controls network completion only; the real hub owns optimistic state and navigation.
@MainActor
final class ControlledRemovalAPI: GmailSearching, GmailMutating, GmailLabelListing {
    var page: GmailPage
    var holdsMailbox = false
    var holdsSearch = false
    var holdsUntrash = false
    /// Lowercased label name to ID, as the account would report it.
    var labelMap: [String: String] = MoveToLabelTests.allLabels
    var rejectsModify = false
    /// Reject just this `modifyMessages` call (1-based, counting every call), letting earlier ones through.
    var rejectsModifyCall: Int?
    /// Threads a move changed; the served folder keeps them only while they still belong in it.
    private var touched: Set<String> = []
    private(set) var modifyCalls: [(ids: [String], add: [String], remove: [String])] = []
    private(set) var labelWrites: [(label: String, on: Bool, id: String)] = []
    private var untrashRequest: CheckedContinuation<Void, Never>?
    private var removals: [String: CheckedContinuation<Void, Error>] = [:]
    private var mailboxRequest: CheckedContinuation<GmailPage, Error>?
    private var searchRequest: CheckedContinuation<GmailPage, Error>?
    private let events: AsyncStream<Void>
    private let started: AsyncStream<Void>.Continuation

    init(_ conversations: [GmailConversation]) {
        page = GmailPage(conversations: conversations, nextPageToken: nil)
        (events, started) = AsyncStream.makeStream(of: Void.self)
    }

    @MainActor
    func mailbox(_ mailbox: Mailbox, pageToken: String?) async throws -> GmailPage {
        guard holdsMailbox else {
            return GmailPage(conversations: page.conversations.filter { !touched.contains($0.id) || $0.belongs(to: mailbox, labelMap: labelMap) },
                             nextPageToken: nil)
        }
        return try await withCheckedThrowingContinuation {
            mailboxRequest = $0
            started.yield()
        }
    }

    @MainActor
    func search(_ query: String, in mailbox: Mailbox?, pageToken: String?) async throws -> GmailPage {
        guard holdsSearch else { return page }
        return try await withCheckedThrowingContinuation {
            searchRequest = $0
            started.yield()
        }
    }

    @MainActor
    func conversation(id: String) async throws -> GmailConversation {
        guard let conversation = page.conversations.first(where: { $0.id == id }) else { throw GmailError.http(404) }
        return conversation
    }

    func unreadInboxCount() async throws -> Int { 0 }
    @MainActor
    func setLabel(_ label: String, on: Bool, threadID: String) async throws {
        labelWrites.append((label, on, threadID))
        started.yield()
    }
    @MainActor
    func modifyMessages(ids: [String], add: [String], remove: [String]) async throws {
        modifyCalls.append((ids, add, remove))
        if rejectsModify || rejectsModifyCall == modifyCalls.count { throw GmailError.http(403) }
        page = GmailPage(conversations: page.conversations.map { $0.applying(ids: ids, add: add, remove: remove) }, nextPageToken: nil)
        touched.formUnion(page.conversations.filter { $0.messages.contains { ids.contains($0.id) } }.map(\.id))
    }
    @MainActor
    func userLabels() async throws -> [GmailLabel] { labelMap.map { GmailLabel(id: $0.value, name: $0.key, type: "user") } }
    @MainActor
    func labelIDs() async throws -> [String: String] { labelMap }
    @MainActor
    func untrash(threadID: String) async throws {
        if holdsUntrash {
            await withCheckedContinuation { untrashRequest = $0; started.yield() }
        }
    }

    func waitForLabelWrites(_ count: Int) async {
        var iterator = events.makeAsyncIterator()
        while labelWrites.count < count { _ = await iterator.next() }
    }

    func waitForUntrash() async {
        var iterator = events.makeAsyncIterator()
        while untrashRequest == nil { _ = await iterator.next() }
    }

    func finishUntrash() {
        untrashRequest?.resume()
        untrashRequest = nil
    }
    func archive(threadID: String) async throws { try await remove(threadID) }
    func trash(threadID: String) async throws { try await remove(threadID) }

    private func remove(_ id: String) async throws {
        try await withCheckedThrowingContinuation {
            removals[id] = $0
            started.yield()
        }
    }

    func waitForRemoval(_ id: String) async {
        var iterator = events.makeAsyncIterator()
        while removals[id] == nil { _ = await iterator.next() }
    }

    func waitForMailbox() async {
        var iterator = events.makeAsyncIterator()
        while mailboxRequest == nil { _ = await iterator.next() }
    }

    func waitForSearch() async {
        var iterator = events.makeAsyncIterator()
        while searchRequest == nil { _ = await iterator.next() }
    }

    func finishRemoval(_ id: String, result: Result<Void, Error>) {
        removals.removeValue(forKey: id)?.resume(with: result)
    }

    func finishMailbox(_ page: GmailPage) {
        let request = mailboxRequest
        mailboxRequest = nil
        request?.resume(returning: page)
    }

    func finishSearch(_ page: GmailPage) {
        let request = searchRequest
        searchRequest = nil
        request?.resume(returning: page)
    }
}

extension GmailConversation {
    /// The thread after Gmail applied one `modifyMessages` call to it.
    func applying(ids: [String], add: [String], remove: [String]) -> GmailConversation {
        GmailConversation(id: id, subject: subject, messages: messages.map { message in
            guard ids.contains(message.id) else { return message }
            var message = message
            message.labelIDs.subtract(remove)
            message.labelIDs.formUnion(add)
            return message
        })
    }
}
