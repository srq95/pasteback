import Testing
@testable import PasteBack

struct AppearanceTests {
    @Test func usesLiquidGlassWhenChosenAndAvailable() {
        #expect(Appearance.liquidGlass.effective(glassAvailable: true) == .liquidGlass)
    }

    /// Liquid Glass needs macOS 26. On older systems the panel looks Classic.
    @Test func fallsBackToClassicWhereLiquidGlassIsUnavailable() {
        #expect(Appearance.liquidGlass.effective(glassAvailable: false) == .classic)
    }

    @Test func classicStaysClassic() {
        #expect(Appearance.classic.effective(glassAvailable: true) == .classic)
    }

    @Test func defaultsToLiquidGlass() {
        #expect(Appearance.default == .liquidGlass)
    }
}

struct ClipKindTests {
    @Test(arguments: ["https://example.com", "http://example.com/a?b=1", "  https://apple.com/mac  \n"])
    func recognisesLinks(text: String) {
        #expect(ClipKind(text) == .link)
    }

    @Test(arguments: ["hello", "see https://example.com for more", "https://a.com\nhttps://b.com", "ftp//nope"])
    func everythingElseIsText(text: String) {
        #expect(ClipKind(text) == .text)
    }
}
