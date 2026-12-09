import Foundation

/// Which destinations the Move to popup offers for a selection.
nonisolated enum MoveToLabelOptions {
    /// The labels `v` can file into, in popup order. Kept apart from `PinnedLabels.defaultNames` so they do not follow the pin list.
    static let sortLabels: [(name: String, letter: String)] = [
        ("Messages", "m"), ("Services", "s"), ("Community", "c"), ("Notes", "n")
    ]

    struct Row: Equatable, Sendable {
        let title: String
        let letter: String
    }

    /// `searchScope` is nil outside a search. The open folder's own row is hidden unless the search covers all mail.
    /// An account whose labels could not be loaded (nil) offers no sort labels.
    static func rows(openFolder: Mailbox, searchScope: SearchScope?, pinned: [String],
                     accountLabels: [[String: String]?]) -> [Row] {
        guard !accountLabels.isEmpty else { return [] }
        let hidesOwnFolder = searchScope != .allMail
        var rows: [Row] = []
        if !(hidesOwnFolder && openFolder == .inbox) { rows.append(Row(title: "Inbox", letter: "i")) }
        for (name, letter) in sortLabels {
            let isPinned = pinned.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
            let inEveryAccount = accountLabels.allSatisfy { $0?[name.lowercased()] != nil }
            var isOpenFolder = false
            if hidesOwnFolder, case .label(let open) = openFolder { isOpenFolder = open.caseInsensitiveCompare(name) == .orderedSame }
            if isPinned, inEveryAccount, !isOpenFolder { rows.append(Row(title: name, letter: letter)) }
        }
        return rows
    }
}
