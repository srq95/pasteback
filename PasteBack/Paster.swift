import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Pastes into the frontmost app by sending it Cmd+V.
///
/// Sending keystrokes to other apps needs the Accessibility permission. Without
/// it, the item is still on the clipboard, so the user can press Cmd+V.
@MainActor
final class Paster {
    enum Outcome: Equatable {
        case pasted, needsPermission
    }

    /// The parts that touch the system, replaceable in tests.
    struct System {
        var isTrusted: (_ prompt: Bool) -> Bool
        var postCommandV: () -> Void
        var after: (_ delay: TimeInterval, _ work: @escaping @MainActor () -> Void) -> Void

        static var live: System { System(
            isTrusted: { prompt in
                // "AXTrustedCheckOptionPrompt" is kAXTrustedCheckOptionPrompt,
                // spelled out because the constant isn't concurrency-safe.
                AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": prompt] as CFDictionary)
            },
            postCommandV: { PasteKey.postCommandV() },
            after: { delay, work in
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    MainActor.assumeIsolated { work() }
                }
            }
        ) }
    }

    /// Long enough for the panel to close and the app underneath to get
    /// keyboard focus back.
    static let delay: TimeInterval = 0.05

    private let system: System
    private var hasPrompted = false

    init(system: System = .live) {
        self.system = system
    }

    /// Sends Cmd+V shortly, or asks for permission (once per launch) if it
    /// isn't granted yet.
    @discardableResult
    func paste() -> Outcome {
        guard system.isTrusted(false) else {
            if !hasPrompted {
                hasPrompted = true
                _ = system.isTrusted(true)
            }
            return .needsPermission
        }
        system.after(Self.delay) { [system] in system.postCommandV() }
        return .pasted
    }
}

/// Finds and presses the V key, wherever the current keyboard layout puts it.
enum PasteKey {
    static func postCommandV() {
        let keyCode = keyCode(for: "v", translate: currentLayoutCharacter)
        let source = CGEventSource(stateID: .combinedSessionState)
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: isDown)
            // Exactly Cmd, even if Ctrl from Ctrl+Cmd+V is still held down.
            event?.flags = .maskCommand
            event?.post(tap: .cgSessionEventTap)
        }
    }

    /// The key code that types `character`, searching all keys; the US key
    /// position if the layout has none.
    static func keyCode(for character: String, translate: (UInt16) -> String?) -> CGKeyCode {
        for code in UInt16(0)..<128 where translate(code) == character {
            return code
        }
        return CGKeyCode(kVK_ANSI_V)
    }

    /// What a key types on the current keyboard layout, with no modifiers.
    private static func currentLayoutCharacter(_ keyCode: UInt16) -> String? {
        guard
            let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
            let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let layoutData = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data

        return layoutData.withUnsafeBytes { bytes -> String? in
            guard let layout = bytes.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else {
                return nil
            }
            var deadKeyState: UInt32 = 0
            var characters = [UniChar](repeating: 0, count: 4)
            var length = 0
            let status = UCKeyTranslate(
                layout, keyCode, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeyState,
                characters.count, &length, &characters
            )
            guard status == noErr, length > 0 else { return nil }
            return String(utf16CodeUnits: characters, count: length).lowercased()
        }
    }
}
