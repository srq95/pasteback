import AppKit
import Testing
@testable import PasteBack

struct PanelPlacementTests {
    let size = NSSize(width: 300, height: 400)
    // macOS screen coordinates: origin at the bottom left, y grows upward.
    let screen = NSRect(x: 0, y: 0, width: 1440, height: 900)

    @Test func opensWithItsTopLeftCornerAtTheMouse() {
        let origin = PanelPlacement.origin(mouse: NSPoint(x: 500, y: 600), size: size, visibleFrame: screen)

        #expect(origin == NSPoint(x: 500, y: 200))
    }

    @Test func staysOnScreenNearTheRightEdge() {
        let origin = PanelPlacement.origin(mouse: NSPoint(x: 1400, y: 600), size: size, visibleFrame: screen)

        #expect(origin.x == 1140)
    }

    @Test func staysOnScreenNearTheBottomEdge() {
        let origin = PanelPlacement.origin(mouse: NSPoint(x: 500, y: 100), size: size, visibleFrame: screen)

        #expect(origin.y == 0)
    }

    @Test func respectsTheMenuBarAndDockArea() {
        let visible = NSRect(x: 0, y: 80, width: 1440, height: 795)
        let origin = PanelPlacement.origin(mouse: NSPoint(x: 500, y: 890), size: size, visibleFrame: visible)

        #expect(origin.y == 475) // top edge at 875, just under the menu bar
    }

    @Test func worksOnASecondScreenLeftOfTheMainOne() {
        let left = NSRect(x: -1920, y: 0, width: 1920, height: 1080)
        let origin = PanelPlacement.origin(mouse: NSPoint(x: -100, y: 700), size: size, visibleFrame: left)

        #expect(origin == NSPoint(x: -300, y: 300))
    }
}

struct PreviewPlacementTests {
    let screen = NSRect(x: 0, y: 0, width: 1440, height: 900)
    let size = NSSize(width: 460, height: 460)

    @Test func opensToTheRightOfThePanel() {
        let panel = NSRect(x: 100, y: 300, width: 390, height: 500)
        let frame = PanelPlacement.previewFrame(beside: panel, size: size, visibleFrame: screen)

        #expect(frame.minX == panel.maxX + PanelPlacement.previewGap)
        #expect(frame.maxY == panel.maxY) // tops line up
    }

    @Test func opensToTheLeftWhenThereIsNoRoomOnTheRight() {
        let panel = NSRect(x: 1000, y: 300, width: 390, height: 500)
        let frame = PanelPlacement.previewFrame(beside: panel, size: size, visibleFrame: screen)

        #expect(frame.maxX == panel.minX - PanelPlacement.previewGap)
    }

    @Test func staysOnScreenVertically() {
        let panel = NSRect(x: 100, y: 0, width: 390, height: 300)
        let frame = PanelPlacement.previewFrame(beside: panel, size: size, visibleFrame: screen)

        #expect(frame.minY >= screen.minY)
    }
}

@MainActor
struct PanelSelectionTests {
    @Test func startsAtTheNewestItem() {
        #expect(PanelModel { _ in Array(0..<5) }.selection == 0)
    }

    @Test func movesDownAndUp() {
        let model = PanelModel { _ in Array(0..<5) }
        model.move(by: 1)
        model.move(by: 1)
        model.move(by: -1)

        #expect(model.selection == 1)
    }

    @Test func stopsAtTheTopAndBottom() {
        let model = PanelModel { _ in Array(0..<5) }
        model.move(by: -1)
        #expect(model.selection == 0)

        for _ in 0..<10 { model.move(by: 1) }
        #expect(model.selection == 4)
    }

    @Test func staysValidWhenTheListIsEmpty() {
        let model = PanelModel<Int> { _ in [] }
        model.move(by: 1)

        #expect(model.selection == nil)
    }

    /// (deleted item, the one highlighted next)
    @Test(arguments: [(0, 1), (2, 3), (4, 3)])
    func deletingTheHighlightedItemHighlightsItsNeighbor(deleted: Int, next: Int) {
        var items = Array(0..<5)
        let model = PanelModel { _ in items }
        model.hover(deleted, mouse: .zero)

        model.remove(deleted, usingKeyboard: true) { items.removeAll { $0 == deleted } }

        #expect(model.selection == next)
    }

    @Test func deletingTheOnlyItemLeavesNothingHighlighted() {
        var items = [7]
        let model = PanelModel { _ in items }

        model.remove(7, usingKeyboard: true) { items = [] }

        #expect(model.selection == nil)
    }

    /// Something copied while the panel is open shifts every position.
    @Test func theHighlightStaysOnItsItemWhenTheListShifts() {
        var items = [1, 2, 3]
        let model = PanelModel { _ in items }
        model.move(by: 1)

        items.insert(9, at: 0)
        #expect(model.selection == 2)

        model.move(by: 1)
        #expect(model.selection == 3)
    }

    @Test func onlyKeyboardMovesAskTheListToScroll() {
        let model = PanelModel { _ in Array(0..<5) }
        model.hover(3, mouse: NSPoint(x: 1, y: 1))
        #expect(model.scrollTarget == nil)

        model.move(by: 1)
        #expect(model.scrollTarget == 4)
    }
}

@MainActor
struct PanelHoverTests {
    @Test func movingTheMouseOverAnItemSelectsIt() {
        let model = PanelModel { _ in Array(0..<5) }
        model.hover(2, mouse: NSPoint(x: 10, y: 10))

        #expect(model.selection == 2)
    }

    /// Moving the mouse off an item, into empty space or out of the panel,
    /// removes the highlight.
    @Test func movingTheMouseOffAnItemClearsTheHighlight() {
        let model = PanelModel { _ in Array(0..<5) }
        model.hover(2, mouse: NSPoint(x: 10, y: 10))
        model.hoverEnded(2, mouse: NSPoint(x: 10, y: 60))

        #expect(model.selection == nil)
    }

    /// Going from one item straight to the next: the old item's "ended" can
    /// arrive after the new item's hover. It must not clear the new one.
    @Test func movingToTheNextItemKeepsItHighlighted() {
        let model = PanelModel { _ in Array(0..<5) }
        model.hover(2, mouse: NSPoint(x: 10, y: 10))
        model.hover(3, mouse: NSPoint(x: 10, y: 20))
        model.hoverEnded(2, mouse: NSPoint(x: 10, y: 21))

        #expect(model.selection == 3)
    }

    @Test func arrowKeysContinueFromTheLastHoveredItem() {
        let model = PanelModel { _ in Array(0..<5) }
        model.hover(2, mouse: NSPoint(x: 10, y: 10))
        model.hoverEnded(2, mouse: NSPoint(x: 10, y: 60))

        model.move(by: 1)

        #expect(model.selection == 3)
    }

    /// When the list scrolls under a mouse that hasn't moved, the item that
    /// ends up under it must not steal or clear the keyboard selection.
    @Test func ignoresHoverWhenOnlyTheListMovedUnderAStillMouse() {
        let model = PanelModel { _ in Array(0..<5) }
        model.hover(0, mouse: NSPoint(x: 10, y: 10))
        model.move(by: 1)
        model.move(by: 1)

        model.hoverEnded(0, mouse: NSPoint(x: 10, y: 10))
        model.hover(1, mouse: NSPoint(x: 10, y: 10))

        #expect(model.selection == 2)
    }

    /// Both events of a move between items can report the same mouse position.
    @Test func enteringTheNextItemWhereTheLastOneEndedHighlightsIt() {
        let model = PanelModel { _ in Array(0..<5) }
        model.hover(2, mouse: NSPoint(x: 10, y: 10))
        model.hoverEnded(2, mouse: NSPoint(x: 10, y: 20))
        model.hover(3, mouse: NSPoint(x: 10, y: 20))

        #expect(model.selection == 3)
    }

    /// Scrolling with the trackpad moves other items under the mouse.
    @Test func scrollingHighlightsTheItemUnderAStillMouse() {
        let model = PanelModel { _ in Array(0..<5) }
        model.hover(0, mouse: NSPoint(x: 10, y: 10))
        model.move(by: 1)

        model.scrolled()
        model.hover(4, mouse: NSPoint(x: 10, y: 10))

        #expect(model.selection == 4)
    }

    @Test func resetStartsFreshAtTheTop() {
        let model = PanelModel { _ in Array(0..<5) }
        model.move(by: 1)
        let before = model.openCount

        model.reset()

        #expect(model.selection == 0)
        #expect(model.openCount == before + 1)
    }

    @Test func resetFixesTheTimeThatTimestampsAreShownRelativeTo() {
        let model = PanelModel { _ in Array(0..<5) }
        let opened = Date(timeIntervalSince1970: 1_000_000)

        model.reset(now: opened)

        #expect(model.openedAt == opened)
    }
}

@MainActor
struct HistoryPanelKeyTests {
    /// Keys must reach the panel even when a view inside it (for example the
    /// list's scroll view after a click) has keyboard focus.
    @Test(arguments: [
        (UInt16(126), HistoryPanel.Key.up),
        (UInt16(125), HistoryPanel.Key.down),
        (UInt16(36), HistoryPanel.Key.choose),
        (UInt16(53), HistoryPanel.Key.dismiss),
    ])
    func keysReachThePanelEvenWhenAnInnerViewHasFocus(keyCode: UInt16, expected: HistoryPanel.Key) throws {
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        let panel = HistoryPanel(contentView: scrollView)
        var received: [HistoryPanel.Key] = []
        panel.onKey = { received.append($0) }
        panel.makeFirstResponder(scrollView)

        let event = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: panel.windowNumber, context: nil, characters: "",
            charactersIgnoringModifiers: "", isARepeat: false, keyCode: keyCode
        ))
        panel.sendEvent(event)

        #expect(received == [expected])
    }

    /// With search, plain letters, digits and Delete belong to the search
    /// field; the panel's own actions use ⌘.
    @Test(arguments: [
        // (key code, characters, modifiers, expected)
        (UInt16(36), "\r", Mods.shift, HistoryPanel.Key.choosePlain),
        (UInt16(18), "1", Mods.command, HistoryPanel.Key.quick(0)),
        (UInt16(25), "9", Mods.command, HistoryPanel.Key.quick(8)),
        (UInt16(51), "", Mods.command, HistoryPanel.Key.delete),
        (UInt16(35), "p", Mods.command, HistoryPanel.Key.togglePin),
        (UInt16(16), "y", Mods.command, HistoryPanel.Key.preview),
    ])
    func commandKeys(keyCode: UInt16, characters: String, modifiers: Mods, expected: HistoryPanel.Key) throws {
        #expect(try keys(for: keyCode, characters, modifiers.flags) == [expected])
    }

    @Test(arguments: [
        (UInt16(18), "1"), (UInt16(35), "p"), (UInt16(51), ""), (UInt16(49), " "),
    ])
    func typingGoesToTheSearchField(keyCode: UInt16, characters: String) throws {
        #expect(try keys(for: keyCode, characters, []).isEmpty)
    }

    private func keys(for keyCode: UInt16, _ characters: String, _ modifiers: NSEvent.ModifierFlags) throws -> [HistoryPanel.Key] {
        let panel = HistoryPanel(contentView: NSView())
        var received: [HistoryPanel.Key] = []
        panel.onKey = { received.append($0) }
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
            windowNumber: panel.windowNumber, context: nil, characters: characters,
            charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode
        ))
        panel.sendEvent(event)
        return received
    }

    @Test func hasNoTitleBarToOffsetTheMouse() {
        let panel = HistoryPanel(contentView: NSView())

        #expect(!panel.styleMask.contains(.titled))
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(panel.canBecomeKey)
    }
}

/// Sendable stand-in for modifier flags in test arguments.
enum Mods: Sendable {
    case none, shift, command
    var flags: NSEvent.ModifierFlags {
        switch self {
        case .none: []
        case .shift: .shift
        case .command: .command
        }
    }
}

@MainActor
struct PanelSearchTests {
    let model = PanelModel { _ in Array(0..<5) }

    @Test func typingResetsTheHighlightToTheFirstMatch() {
        model.move(by: 3)
        model.query = "a"

        #expect(model.selection == 0)
    }

    @Test func escapeClearsTheSearchFirst() {
        model.query = "abc"

        #expect(model.escape() == .clearedSearch)
        #expect(model.query.isEmpty)
        #expect(model.escape() == .close)
    }

    @Test func resetClearsTheSearch() {
        model.query = "abc"
        model.reset()

        #expect(model.query.isEmpty)
    }
}

struct SearchMatchTests {
    @Test func emptySearchMatchesEverything() {
        #expect(SearchMatch.matches(query: "", in: ["anything"]))
    }

    @Test func ignoresCaseAndAccents() {
        #expect(SearchMatch.matches(query: "cafe", in: ["Café Menu"]))
        #expect(SearchMatch.matches(query: "MENU", in: ["Café Menu"]))
    }

    /// Every word must appear, in any order and any field.
    @Test func everyWordMustMatchSomewhere() {
        #expect(SearchMatch.matches(query: "safari link", in: ["https://link.example", "Safari"]))
        #expect(!SearchMatch.matches(query: "safari invoice", in: ["https://link.example", "Safari"]))
    }
}
