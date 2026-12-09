import Foundation
import Observation

nonisolated enum MailRemovalKind: Sendable, Equatable {
    case archive
    case trash
    /// Filed under "Inbox" or a sort label name.
    case move(to: String)
}

nonisolated struct MailRemovalReceipt: Sendable {
    let key: ConversationKey
    let kind: MailRemovalKind
    let labels: Set<String>
    /// For a move: each modified message's INBOX, UNREAD and sort-label state before the change.
    var priorLabels: [String: Set<String>] = [:]

    var archiving: Bool { kind == .archive }

    init(key: ConversationKey, kind: MailRemovalKind, labels: Set<String>, priorLabels: [String: Set<String>] = [:]) {
        self.key = key
        self.kind = kind
        self.labels = labels
        self.priorLabels = priorLabels
    }

    init(key: ConversationKey, archiving: Bool, labels: Set<String>) {
        self.init(key: key, kind: archiving ? .archive : .trash, labels: labels)
    }
}

/// One accepted action (possibly a batch). Both the banner and Edit > Undo use this same operation.
@MainActor
@Observable
final class MailRemovalUndo {
    let id = UUID()
    let kind: MailRemovalKind
    let count: Int
    private(set) var isRestoring = false
    private(set) var error: String?
    private var remaining: [MailRemovalReceipt]
    @ObservationIgnored private let hub: MailHub
    @ObservationIgnored private weak var manager: UndoManager?

    init(receipts: [MailRemovalReceipt], hub: MailHub) {
        remaining = receipts
        kind = receipts.first?.kind ?? .archive
        count = receipts.count
        self.hub = hub
    }

    var canUndo: Bool { !remaining.isEmpty && !isRestoring }
    var isUndone: Bool { remaining.isEmpty }
    var archiving: Bool { kind == .archive }
    var actionName: String {
        switch kind {
        case .archive: String(localized: "Archive")
        case .trash: String(localized: "Move to Trash")
        case .move: String(localized: "Move")
        }
    }
    var confirmation: String {
        if isUndone { return String(localized: "Action undone") }
        if let error { return String(localized: "Couldn’t undo: \(error)") }
        switch kind {
        case .archive:
            return count == 1 ? String(localized: "Conversation archived") : String(localized: "\(count) conversations archived")
        case .trash:
            return count == 1 ? String(localized: "Conversation moved to Trash") : String(localized: "\(count) conversations moved to Trash")
        case .move(let target):
            return count == 1 ? String(localized: "Conversation moved to \(target)") : String(localized: "\(count) conversations moved to \(target)")
        }
    }

    func register(with manager: UndoManager?) {
        self.manager = manager
        guard canUndo, let manager else { return }
        manager.registerUndo(withTarget: self) { target in target.undo() }
        manager.setActionName(actionName)
    }

    @discardableResult
    func undo() -> Task<Void, Never>? {
        guard canUndo else { return nil }
        isRestoring = true
        error = nil
        manager?.removeAllActions(withTarget: self)
        let restoration = hub.restoreRemovals(remaining)
        return Task {
            let failures = await restoration.value
            remaining = failures.map(\.receipt)
            error = failures.first?.error
            isRestoring = false
            // Failed inverses remain retryable; successful items are never sent twice.
            if !failures.isEmpty { register(with: manager) }
        }
    }
}
