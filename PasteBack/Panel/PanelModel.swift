import AppKit
import Observation

/// Which history item is highlighted in the panel.
@MainActor
@Observable
final class PanelModel {
    var selection = 0
    /// Goes up each time the panel opens. The view uses it as its identity, so
    /// every opening starts fresh: scrolled to the top, no leftover hover.
    private(set) var openCount = 0

    @ObservationIgnored private var lastMouse: NSPoint?

    func reset() {
        selection = 0
        lastMouse = nil
        openCount += 1
    }

    func move(by delta: Int, count: Int) {
        selection = min(max(selection + delta, 0), max(count - 1, 0))
    }

    /// The mouse is over the item at `index`. Selects it only if the mouse
    /// itself moved: when the list scrolls under a still mouse (because of the
    /// arrow keys), the keyboard selection wins.
    func hover(index: Int, mouse: NSPoint) {
        defer { lastMouse = mouse }
        guard mouse != lastMouse else { return }
        selection = index
    }
}

/// Where the panel opens.
enum PanelPlacement {
    /// The panel's bottom-left origin, so that its top-left corner sits at the
    /// mouse, moved as needed to stay fully inside the screen's visible area
    /// (which excludes the menu bar and Dock).
    static func origin(mouse: NSPoint, size: NSSize, visibleFrame: NSRect) -> NSPoint {
        let x = min(max(mouse.x, visibleFrame.minX), visibleFrame.maxX - size.width)
        let top = min(max(mouse.y, visibleFrame.minY + size.height), visibleFrame.maxY)
        return NSPoint(x: x, y: top - size.height)
    }
}
