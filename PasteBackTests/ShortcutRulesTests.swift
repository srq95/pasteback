import AppKit
import KeyboardShortcuts
import Testing
@testable import PasteBack

@MainActor
struct ShortcutRulesTests {
    typealias Shortcut = KeyboardShortcuts.Shortcut

    @Test func theDefaultIsFine() {
        #expect(ShortcutRules.check(Shortcut(.v, modifiers: [.control, .command])) == .ok)
    }

    /// Without ⌘, ⌃ or ⌥ the shortcut would fire while typing.
    @Test(arguments: [NSEvent.ModifierFlags(), .shift])
    func needsARealModifier(modifiers: NSEvent.ModifierFlags) {
        guard case .notAllowed = ShortcutRules.check(Shortcut(.v, modifiers: modifiers)) else {
            Issue.record("expected notAllowed"); return
        }
    }

    /// Taking these over would break copy, paste, quit… in every app.
    @Test(arguments: [KeyboardShortcuts.Key.c, .v, .x, .z, .a, .q, .w, .tab, .space])
    func refusesEssentialCommandShortcuts(key: KeyboardShortcuts.Key) {
        guard case .notAllowed = ShortcutRules.check(Shortcut(key, modifiers: .command)) else {
            Issue.record("expected notAllowed for ⌘\(key)"); return
        }
    }

    @Test func warnsAboutPasteAndMatchStyle() {
        guard case .warning(let message) = ShortcutRules.check(Shortcut(.v, modifiers: [.shift, .command])) else {
            Issue.record("expected a warning"); return
        }
        #expect(message.contains("Paste and Match Style"))
    }

    @Test func warnsAboutFindersMoveShortcut() {
        guard case .warning = ShortcutRules.check(Shortcut(.v, modifiers: [.option, .command])) else {
            Issue.record("expected a warning"); return
        }
    }

    @Test func splitsAShortcutIntoKeyCaps() {
        #expect(ShortcutRules.keyCaps(Shortcut(.v, modifiers: [.command, .control])) == ["⌃", "⌘", "V"])
        #expect(ShortcutRules.keyCaps(Shortcut(.v, modifiers: [.shift, .option, .command, .control])) == ["⌃", "⌥", "⇧", "⌘", "V"])
    }

    @Test func modifierCapsWhileRecording() {
        #expect(ShortcutRules.keyCaps(modifiers: [.command, .shift]) == ["⇧", "⌘"])
    }
}
