import AppKit

/// A floating panel that takes keyboard input without activating PasteBack,
/// so the app you were using stays frontmost and can receive the paste.
final class HistoryPanel: NSPanel {
    enum Key: Equatable, Sendable {
        case up, down, choose, choosePlain, dismiss, delete, togglePin
        /// 1–9: paste the item at this position (0-based) straight away.
        case quick(Int)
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
        if event.type == .keyDown, let key = Self.key(for: event) {
            onKey?(key)
            return
        }
        super.sendEvent(event)
    }

    private static func key(for event: NSEvent) -> Key? {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        switch event.keyCode {
        case 126: return .up                                            // ↑
        case 125: return .down                                          // ↓
        case 36, 76: return modifiers == .shift ? .choosePlain : .choose // Return, keypad Enter
        case 53: return .dismiss                                        // Esc
        case 51, 117: return modifiers.isEmpty ? .delete : nil          // Delete, Forward Delete
        default: break
        }
        // Letters and digits by what they type, so they work on any layout.
        guard modifiers.isEmpty, let typed = event.charactersIgnoringModifiers?.lowercased() else { return nil }
        if typed == "p" { return .togglePin }
        if let digit = Int(typed), (1...9).contains(digit) { return .quick(digit - 1) }
        return nil
    }
}
