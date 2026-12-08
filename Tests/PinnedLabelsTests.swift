import Testing
@testable import Postie

@Suite("Pinned labels")
@MainActor
struct PinnedLabelsTests {
    private static let defaults = ["Messages", "Services", "Community", "Notes"]

    @Test("No value or malformed text gives the default; a stored list keeps its order; encoding round-trips")
    func defaultMalformedAndRoundTrip() {
        #expect(PinnedLabels(rawValue: "")?.names == Self.defaults)
        #expect(PinnedLabels(rawValue: "not json")?.names == Self.defaults)
        #expect(PinnedLabels(rawValue: "{\"a\":1}")?.names == Self.defaults)
        #expect(PinnedLabels(rawValue: "[\"Receipts\",\"Projects/Notes\"]")?.names == ["Receipts", "Projects/Notes"])
        let list = PinnedLabels(names: ["Notes", "Projects/Notes", "Messages"])
        #expect(PinnedLabels(rawValue: list.rawValue) == list)
        #expect(PinnedLabels(names: []).rawValue == "[]")
        #expect(PinnedLabels(rawValue: "[]")?.names == [])
    }

    @Test("Pin, unpin and move change the order; case-only duplicates are rejected; encoding keeps the order")
    func pinUnpinAndMove() {
        var list = PinnedLabels(names: ["Messages", "Services", "Community", "Notes"])
        let added = list.pin("Receipts")
        let lowerDuplicate = list.pin("receipts")
        let upperDuplicate = list.pin("NOTES")
        #expect(added)
        #expect(!lowerDuplicate)
        #expect(!upperDuplicate)
        list.unpin("Services")
        list.move("Notes", before: "Messages")
        #expect(list.names == ["Notes", "Messages", "Community", "Receipts"])
        #expect(PinnedLabels(rawValue: list.rawValue)?.names == list.names)
    }
}
