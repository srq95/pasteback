import AppKit
import Observation

/// Which history item is highlighted in the panel.
@MainActor
@Observable
final class PanelModel {
    var selection = 0

    func move(by delta: Int, count: Int) {
        selection = min(max(selection + delta, 0), max(count - 1, 0))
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
