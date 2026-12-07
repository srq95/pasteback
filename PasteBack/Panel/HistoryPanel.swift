import AppKit

/// A floating panel that takes keyboard input without activating PasteBack,
/// so the app you were using stays frontmost and can receive the paste.
final class HistoryPanel: NSPanel {
    enum Key {
        case up, down, choose, dismiss
    }

    var onKey: ((Key) -> Void)?
    /// Called when the panel loses focus, for example after a click elsewhere.
    var onResignKey: (() -> Void)?

    init(contentView: NSView) {
        super.init(
            contentRect: NSRect(origin: .zero, size: contentView.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        self.contentView = contentView
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isMovableByWindowBackground = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .none // appear instantly
    }

    // A non-activating panel only gets arrow keys and Enter if it can become key.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }

    /// Handles the panel's keys before any view inside it sees them. Otherwise
    /// a focused view, such as the list's scroll view after a click, would use
    /// the arrow keys to scroll instead.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, let key = Self.key(for: event.keyCode) {
            onKey?(key)
            return
        }
        super.sendEvent(event)
    }

    private static func key(for keyCode: UInt16) -> Key? {
        switch keyCode {
        case 126: .up           // ↑
        case 125: .down         // ↓
        case 36, 76: .choose    // Return, keypad Enter
        case 53: .dismiss       // Esc
        default: nil
        }
    }
}
