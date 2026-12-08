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

    /// Adds `name` at the end. Returns false, changing nothing, if a name that differs only by case is already pinned.
    @discardableResult
    mutating func pin(_ name: String) -> Bool {
        guard !names.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) else { return false }
        names.append(name)
        return true
    }

    mutating func unpin(_ name: String) { names.removeAll { $0 == name } }

    /// Puts `name` directly above `other`. Does nothing if either is not pinned.
    mutating func move(_ name: String, before other: String) {
        guard name != other, let from = names.firstIndex(of: name), names.contains(other) else { return }
        names.remove(at: from)
        names.insert(name, at: names.firstIndex(of: other)!)
    }

    /// The label folders to show after the system folders.
    var mailboxes: [Mailbox] { names.map(Mailbox.label) }
}

extension Mailbox {
    /// Sidebar and menu order: the system folders, then the pinned labels.
    static func folders(pinned: PinnedLabels) -> [Mailbox] { system + pinned.mailboxes }
}
