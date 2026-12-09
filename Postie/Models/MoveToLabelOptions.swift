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

    static func rows(openFolder: Mailbox, searchScope: SearchScope?, pinned: [String],
                     accountLabels: [[String: String]?]) -> [Row] {
        [Row(title: "Inbox", letter: "i")] + sortLabels.map { Row(title: $0.name, letter: $0.letter) }
    }
}
