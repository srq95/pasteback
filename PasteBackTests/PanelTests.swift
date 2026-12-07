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

@MainActor
struct PanelSelectionTests {
    @Test func startsAtTheNewestItem() {
        #expect(PanelModel().selection == 0)
    }

    @Test func movesDownAndUp() {
        let model = PanelModel()
        model.move(by: 1, count: 5)
        model.move(by: 1, count: 5)
        model.move(by: -1, count: 5)

        #expect(model.selection == 1)
    }

    @Test func stopsAtTheTopAndBottom() {
        let model = PanelModel()
        model.move(by: -1, count: 3)
        #expect(model.selection == 0)

        for _ in 0..<10 { model.move(by: 1, count: 3) }
        #expect(model.selection == 2)
    }

    @Test func staysValidWhenTheListIsEmpty() {
        let model = PanelModel()
        model.move(by: 1, count: 0)

        #expect(model.selection == 0)
    }
}
