import AppKit
import KeyboardShortcuts

/// Which shortcuts make sense for opening PasteBack, and how to show them.
@MainActor
enum ShortcutRules {
    enum Verdict: Equatable {
        case ok
        /// Allowed, but takes something away from other apps.
        case warning(String)
        /// Refused, with the reason.
        case notAllowed(String)
    }

    /// The quick picks shown as buttons.
    static let suggestions: [KeyboardShortcuts.Shortcut] = [
        .init(.v, modifiers: [.control, .command]),
        .init(.v, modifiers: [.control, .option]),
        .init(.v, modifiers: [.option, .command]),
        .init(.v, modifiers: [.shift, .command]),
    ]

    private static let essential: [KeyboardShortcuts.Key: String] = [
        .c: "Copy", .v: "Paste", .x: "Cut", .z: "Undo", .a: "Select All",
        .q: "Quit", .w: "Close Window", .tab: "switching apps", .space: "Spotlight",
        .h: "Hide", .m: "Minimize", .s: "Save",
    ]

    static func check(_ shortcut: KeyboardShortcuts.Shortcut) -> Verdict {
        let modifiers = shortcut.modifiers.intersection([.command, .control, .option, .shift])
        guard !modifiers.intersection([.command, .control, .option]).isEmpty else {
            return .notAllowed("Include ⌘, ⌃ or ⌥, so the shortcut doesn't fire while you type.")
        }
        if modifiers == .command, let key = shortcut.key, let name = essential[key] {
            return .notAllowed("\(keyCaps(shortcut).joined()) is \(name) in every app.")
        }
        if shortcut.key == .v, modifiers == [.shift, .command] {
            return .warning("Many apps use ⇧⌘V for “Paste and Match Style”; it won't work there while PasteBack uses it.")
        }
        if shortcut.key == .v, modifiers == [.option, .command] {
            return .warning("In Finder, ⌥⌘V moves copied files; it won't work there while PasteBack uses it.")
        }
        return .ok
    }

    /// Key caps in the standard macOS order: ⌃ ⌥ ⇧ ⌘, then the key.
    static func keyCaps(_ shortcut: KeyboardShortcuts.Shortcut) -> [String] {
        let modifierSymbols = keyCaps(modifiers: shortcut.modifiers)
        let key = shortcut.description.filter { !"⌃⌥⇧⌘".contains($0) }
        return modifierSymbols + [key]
    }

    static func keyCaps(modifiers: NSEvent.ModifierFlags) -> [String] {
        [(NSEvent.ModifierFlags.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
            .filter { modifiers.contains($0.0) }
            .map(\.1)
    }
}
