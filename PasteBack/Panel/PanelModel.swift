import AppKit
import Observation

/// Which history item is highlighted in the panel, and when it was opened.
@MainActor
@Observable
final class PanelModel {
    enum EscapeResult { case clearedSearch, close }

    /// The search text. Typing starts again from the first match.
    var query = "" {
        didSet {
            guard query != oldValue else { return }
            setSelection(0)
            anchor = 0
            scrollTarget = 0
        }
    }

    /// Esc first clears the search, then closes the panel.
    func escape() -> EscapeResult {
        guard !query.isEmpty else { return .close }
        query = ""
        return .clearedSearch
    }

    /// Whether the larger preview beside the panel is showing.
    var isPreviewing = false

    /// The highlighted item, or nil when the mouse is over empty space.
    private(set) var selection: Int? = 0
    /// Set only by the arrow keys: the list scrolls to keep this item visible.
    /// Hovering never scrolls, or the list would move under the mouse.
    private(set) var scrollTarget: Int?
    /// Goes up each time the panel opens. The view uses it as its identity, so
    /// every opening starts fresh: scrolled to the top, no leftover hover.
    private(set) var openCount = 0
    /// Timestamps ("5 min ago") are worked out once, relative to this, instead
    /// of updating every second while the panel is open.
    private(set) var openedAt = Date.now

    /// Where the arrow keys continue from when nothing is highlighted.
    @ObservationIgnored private var anchor = 0
    @ObservationIgnored private var lastMouse: NSPoint?

    func reset(now: Date = .now) {
        query = ""
        isPreviewing = false
        setSelection(0)
        scrollTarget = nil
        anchor = 0
        lastMouse = nil
        openedAt = now
        openCount += 1
    }

    func move(by delta: Int, count: Int) {
        guard count > 0 else {
            setSelection(nil)
            return
        }
        let index = min(max((selection ?? anchor) + delta, 0), count - 1)
        setSelection(index)
        anchor = index
        scrollTarget = index
    }

    /// After a delete, keeps the highlight on an item that still exists.
    func keepInRange(count: Int) {
        guard let selection else { return }
        setSelection(count == 0 ? nil : min(selection, count - 1))
    }

    /// The mouse is over the item at `index`.
    func hover(index: Int, mouse: NSPoint) {
        guard mouseMoved(to: mouse) else { return }
        setSelection(index)
        anchor = index
    }

    /// The mouse left the item at `index`, into empty space, another item, or
    /// out of the panel.
    func hoverEnded(index: Int, mouse: NSPoint) {
        guard mouseMoved(to: mouse), selection == index else { return }
        setSelection(nil)
    }

    /// Hover changes are ignored when the mouse didn't move: then it's the list
    /// that scrolled under it (because of the arrow keys), and the keyboard wins.
    private func mouseMoved(to mouse: NSPoint) -> Bool {
        defer { lastMouse = mouse }
        return mouse != lastMouse
    }

    /// Only assigns on a real change, so hovering within one item doesn't
    /// redraw the list on every mouse movement.
    private func setSelection(_ value: Int?) {
        if selection != value { selection = value }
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

    static let previewGap: CGFloat = 10

    /// The preview sits beside the panel, tops aligned: on the right if it
    /// fits, otherwise on the left; kept inside the screen.
    static func previewFrame(beside panel: NSRect, size: NSSize, visibleFrame: NSRect) -> NSRect {
        let rightX = panel.maxX + previewGap
        let x = rightX + size.width <= visibleFrame.maxX ? rightX : panel.minX - previewGap - size.width
        let top = min(max(panel.maxY, visibleFrame.minY + size.height), visibleFrame.maxY)
        return NSRect(x: x, y: top - size.height, width: size.width, height: size.height)
    }
}
