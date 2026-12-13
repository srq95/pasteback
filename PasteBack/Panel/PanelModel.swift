import AppKit
import Observation

/// Which history item is highlighted in the panel, and when it was opened.
///
/// Items are tracked by identity, never by position: positions shift when
/// something is deleted, pinned or copied while the panel is open, and the
/// highlight (and so Delete or Return) would land on a different item.
@MainActor
@Observable
final class PanelModel<ID: Hashable> {
    enum EscapeResult { case clearedSearch, close }

    /// The items in the list right now, in order.
    @ObservationIgnored private let itemIDs: (_ query: String) -> [ID]

    init(itemIDs: @escaping (_ query: String) -> [ID]) {
        self.itemIDs = itemIDs
        selection = itemIDs("").first
    }

    private var ids: [ID] { itemIDs(query) }

    /// The search text. Typing starts again from the first match.
    var query = "" {
        didSet {
            guard query != oldValue else { return }
            let first = ids.first
            setSelection(first)
            anchor = 0
            scrollTarget = first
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
    private(set) var selection: ID?
    /// Set only by the keyboard: the list scrolls to keep this item visible.
    /// Hovering never scrolls, or the list would move under the mouse.
    private(set) var scrollTarget: ID?
    /// Goes up each time the panel opens. The view uses it as its identity, so
    /// every opening starts fresh: scrolled to the top, no leftover hover.
    private(set) var openCount = 0
    /// Timestamps ("5 min ago") are worked out once, relative to this, instead
    /// of updating every second while the panel is open.
    private(set) var openedAt = Date.now

    /// The panel's size and arrow for this opening.
    private(set) var layout = PanelPlacement.Layout()

    /// The position the arrow keys continue from when nothing is highlighted.
    @ObservationIgnored private var anchor = 0
    @ObservationIgnored private var lastMouse: NSPoint?
    /// The keyboard was used last, so rows moving under a still mouse don't
    /// take the highlight. Moving the mouse or scrolling ends it.
    @ObservationIgnored private var keyboardLeads = false

    func reset(layout: PanelPlacement.Layout = .init(), now: Date = .now) {
        self.layout = layout
        query = ""
        isPreviewing = false
        setSelection(ids.first)
        scrollTarget = nil
        anchor = 0
        lastMouse = nil
        keyboardLeads = false
        openedAt = now
        openCount += 1
    }

    func move(by delta: Int) {
        keyboardLeads = true
        let ids = ids
        guard !ids.isEmpty else {
            setSelection(nil)
            return
        }
        let current = selection.flatMap(ids.firstIndex(of:)) ?? anchor
        let index = min(max(current + delta, 0), ids.count - 1)
        setSelection(ids[index])
        anchor = index
        scrollTarget = ids[index]
    }

    /// Runs `change`, which removes `id` from the list. If it was highlighted,
    /// the highlight goes to the item that takes its place.
    func remove(_ id: ID, usingKeyboard: Bool, change: () -> Void) {
        let index = ids.firstIndex(of: id)
        let wasSelected = selection == id
        change()
        keyboardLeads = usingKeyboard
        guard wasSelected, let index else { return }
        let ids = ids
        anchor = min(index, max(ids.count - 1, 0))
        setSelection(ids.isEmpty ? nil : ids[anchor])
    }

    /// Pinning with the keyboard moves the item: keep it highlighted, in view.
    func followSelection() {
        keyboardLeads = true
        scrollTarget = selection
    }

    /// The list was scrolled with the wheel or trackpad: the item that ends up
    /// under the mouse gets the highlight, even if the mouse didn't move.
    func scrolled() {
        keyboardLeads = false
    }

    /// The mouse is over this item.
    func hover(_ id: ID, mouse: NSPoint) {
        guard mouseLeads(at: mouse) else { return }
        setSelection(id)
        if let index = ids.firstIndex(of: id) { anchor = index }
    }

    /// The mouse left this item, into empty space, another item, or out of the
    /// panel.
    func hoverEnded(_ id: ID, mouse: NSPoint) {
        guard mouseLeads(at: mouse), selection == id else { return }
        setSelection(nil)
    }

    private func mouseLeads(at mouse: NSPoint) -> Bool {
        if mouse != lastMouse { keyboardLeads = false }
        lastMouse = mouse
        return !keyboardLeads
    }

    /// Only assigns on a real change, so hovering within one item doesn't
    /// redraw the list on every mouse movement.
    private func setSelection(_ value: ID?) {
        if selection != value { selection = value }
    }
}

/// Where the panel opens, as chosen in Settings.
enum PanelPosition: String, CaseIterable, Identifiable {
    case caret, mouse, center

    static let storageKey = "panelPosition"
    static let `default` = PanelPosition.caret

    var id: String { rawValue }

    var title: String {
        switch self {
        case .caret: "Typing cursor"
        case .mouse: "Mouse pointer"
        case .center: "Screen center"
        }
    }
}

/// Where the panel opens.
enum PanelPlacement {
    struct Layout: Equatable {
        var height = HistoryPanelView.size.height
        var arrow: PanelArrow?
    }

    /// Space between the typing cursor and the panel (or its arrow).
    static let caretGap: CGFloat = 3
    static let maxArrowOffset: CGFloat = 26
    /// How far the panel's left side sits before the cursor.
    static let caretIndent: CGFloat = 44

    /// Just below the line being typed on, or above it if there's more room
    /// there, so the text stays visible. A little shorter if neither side fits
    /// the whole panel. The arrow is only shown for an exact cursor position.
    static func beside(_ target: NSRect, showsArrow: Bool, visibleFrame: NSRect) -> (frame: NSRect, layout: Layout) {
        let arrowHeight = showsArrow ? PanelArrow.height : 0
        let wanted = HistoryPanelView.size.height + arrowHeight
        let below = target.minY - caretGap - visibleFrame.minY
        let above = visibleFrame.maxY - target.maxY - caretGap
        let isBelow = below >= wanted || below >= above
        let height = min(wanted, isBelow ? below : above)

        let width = HistoryPanelView.size.width
        let indent = showsArrow ? caretIndent : 0
        let x = min(max(target.minX - indent, visibleFrame.minX), visibleFrame.maxX - width)
        let y = isBelow ? target.minY - caretGap - height : target.maxY + caretGap

        // The arrow can't be on a rounded corner. At the screen's side it may be
        // a little off the cursor, never more.
        let wantedTip = target.midX - x
        let margin = PanelShape.cornerRadius + PanelArrow.halfWidth
        let tip = min(max(wantedTip, margin), width - margin)
        if showsArrow, abs(tip - wantedTip) > maxArrowOffset {
            return beside(target, showsArrow: false, visibleFrame: visibleFrame)
        }
        return (
            NSRect(x: x, y: y, width: width, height: height),
            Layout(height: height, arrow: showsArrow ? PanelArrow(edge: isBelow ? .top : .bottom, x: tip) : nil)
        )
    }

    static func centered(size: NSSize, visibleFrame: NSRect) -> NSPoint {
        NSPoint(x: visibleFrame.midX - size.width / 2, y: visibleFrame.midY - size.height / 2)
    }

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
