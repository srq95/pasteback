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
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        self.contentView = contentView
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .utilityWindow
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(button)?.isHidden = true
        }
    }

    // A non-activating panel only gets arrow keys and Enter if it can become key.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }

    override func keyDown(with event: NSEvent) {
        switch Int(event.keyCode) {
        case 126: onKey?(.up)             // ↑
        case 125: onKey?(.down)           // ↓
        case 36, 76: onKey?(.choose)      // Return, keypad Enter
        case 53: onKey?(.dismiss)         // Esc
        default: super.keyDown(with: event)
        }
    }

    // Esc can also arrive as the standard "cancel" action.
    override func cancelOperation(_ sender: Any?) {
        onKey?(.dismiss)
    }
}
