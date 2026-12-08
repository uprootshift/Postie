import Foundation

/// The Gmail labels pinned as sidebar folders, in order.
/// Stored as JSON text so `@AppStorage` can hold it.
nonisolated struct PinnedLabels: RawRepresentable, Equatable, Sendable {
    static let defaultNames = ["Messages", "Services", "Community", "Notes"]

    var names: [String]

    init(names: [String]) { self.names = names }

    /// Anything that is not a JSON list of strings gives the default.
    init?(rawValue: String) {
        if let data = rawValue.data(using: .utf8), let names = try? JSONDecoder().decode([String].self, from: data) {
            self.names = names
        } else {
            self.names = Self.defaultNames
        }
    }

    var rawValue: String {
        guard let data = try? JSONEncoder().encode(names), let text = String(data: data, encoding: .utf8) else { return "[]" }
        return text
    }

    /// The label folders to show after the system folders.
    var mailboxes: [Mailbox] { names.map(Mailbox.label) }
}

extension Mailbox {
    /// Sidebar and menu order: the system folders, then the pinned labels.
    static func folders(pinned: PinnedLabels) -> [Mailbox] { system + pinned.mailboxes }
}
