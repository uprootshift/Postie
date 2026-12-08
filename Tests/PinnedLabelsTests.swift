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
}
