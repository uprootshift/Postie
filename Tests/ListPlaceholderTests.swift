import Testing
@testable import Postie

@Suite("List placeholder")
@MainActor
struct ListPlaceholderTests {
    @Test("An empty label folder names the label and uses its symbol; system folders are left alone")
    func labelFolderEmptyState() throws {
        let notes = try #require(ListPlaceholder.labelEmptyState(for: .label("Notes")))
        #expect(notes.title == "No conversations labelled Notes")
        #expect(notes.symbol == "note.text")
        let nested = try #require(ListPlaceholder.labelEmptyState(for: .label("Projects/Receipts")))
        #expect(nested.title == "No conversations labelled Projects/Receipts")
        #expect(nested.symbol == "tag")
        #expect(ListPlaceholder.labelEmptyState(for: .inbox) == nil)
        #expect(ListPlaceholder.labelEmptyState(for: .trash) == nil)
    }
}
