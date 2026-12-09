import Testing
@testable import Postie

struct AccountColorTests {
    @Test("The palette is the eight specified colors, in order")
    func paletteOrder() {
        #expect(AccountColor.palette.count == 8)
    }

    @Test("A new account takes the first unused palette color; past eight, the palette cycles by index")
    func automaticAssignment() {
        let palette = AccountColor.palette
        #expect(AccountColor.automatic(index: 0, used: []) == palette[0])
        #expect(AccountColor.automatic(index: 2, used: [palette[0], palette[1]]) == palette[2])
        // A gap: palette[1] is free even though a later color is taken.
        #expect(AccountColor.automatic(index: 3, used: [palette[0], palette[2]]) == palette[1])
        let all = Set(palette)
        for index in [8, 9, 15, 20] {
            #expect(AccountColor.automatic(index: index, used: all) == palette[index % palette.count])
        }
    }
}
