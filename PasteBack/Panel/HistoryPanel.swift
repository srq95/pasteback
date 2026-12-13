import AppKit

/// A floating panel that takes keyboard input without activating PasteBack,
/// so the app you were using stays frontmost and can receive the paste.
final class HistoryPanel: NSPanel {
    enum Key: Equatable, Sendable {
        case up, down, choose, choosePlain, dismiss, delete, togglePin, preview
        /// 1–9: paste the item at this position (0-based) straight away.
        case quick(Int)
    }

    var onKey: ((Key) -> Void)?
    /// Whether there's search text, which Backspace then edits.
    var isSearching: () -> Bool = { true }
    /// Called when the list is scrolled with the wheel or trackpad.
    var onScroll: (() -> Void)?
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
        if event.type == .keyDown, isPlainDelete(event), !isSearching(), !isComposingText {
            // Holding Backspace to clear a search stops here: only a new press
            // deletes an item.
            if !event.isARepeat { onKey?(.delete) }
            return
        }
        if event.type == .scrollWheel { onScroll?() }
        super.sendEvent(event)
    }

    private func isPlainDelete(_ event: NSEvent) -> Bool {
        (event.keyCode == 51 || event.keyCode == 117)
            && event.modifierFlags.isDisjoint(with: [.command, .control, .option, .shift])
    }

    /// An input method (Japanese, Chinese…) has unfinished text in the search
    /// field, which isn't part of the search yet.
    private var isComposingText: Bool {
        (firstResponder as? NSTextView)?.hasMarkedText() ?? false
    }

    /// PasteBack has no Edit menu (it lives in the menu bar), so the standard
    /// editing shortcuts are wired up here for the search field.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let action: Selector? = switch (modifiers, event.charactersIgnoringModifiers?.lowercased()) {
        case (.command, "x"): #selector(NSText.cut(_:))
        case (.command, "c"): #selector(NSText.copy(_:))
        case (.command, "v"): #selector(NSText.paste(_:))
        case (.command, "a"): #selector(NSText.selectAll(_:))
        case (.command, "z"): Selector(("undo:"))
        case ([.command, .shift], "z"): Selector(("redo:"))
        default: nil
        }
        if let action, NSApp.sendAction(action, to: nil, from: self) { return true }
        return super.performKeyEquivalent(with: event)
    }

    /// Keys the panel always handles itself. Everything else (letters, digits,
    /// ⌘A…) goes to the search field; plain Backspace only while searching.
    private static func key(for event: NSEvent) -> Key? {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        switch event.keyCode {
        case 126: return .up                                            // ↑
        case 125: return .down                                          // ↓
        case 36, 76: return modifiers == .shift ? .choosePlain : .choose // Return, keypad Enter
        case 53: return .dismiss                                        // Esc
        default: break
        }
        guard modifiers == .command else { return nil }
        if event.keyCode == 51 || event.keyCode == 117 { return .delete } // ⌘⌫
        // Letters and digits by what they type, so they work on any layout.
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "p": return .togglePin
        case "y": return .preview
        case let typed?:
            if let digit = Int(typed), (1...9).contains(digit) { return .quick(digit - 1) }
            return nil
        case nil: return nil
        }
    }
}
