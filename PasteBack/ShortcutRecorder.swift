import AppKit
import KeyboardShortcuts
import SwiftUI

/// The shortcut's Settings rows. "Change…" listens for the next key combination
/// you press; the menu sets a common choice in one click.
struct ShortcutRecorder: View {
    let name: KeyboardShortcuts.Name

    @State private var current: KeyboardShortcuts.Shortcut?
    @State private var isRecording = false
    @State private var heldModifiers: NSEvent.ModifierFlags = []
    @State private var message: ShortcutRules.Verdict = .ok
    @State private var listener = KeyListener()

    var body: some View {
        Group {
            SettingRow("Shortcut", detail: feedback, symbol: "keyboard") {
                HStack(spacing: 10) {
                    keys
                    if isRecording {
                        Button("Cancel", action: stopRecording)
                            .keyboardShortcut(.cancelAction)
                    } else {
                        Button("Change…", action: startRecording)
                    }
                }
            }
            SettingPicker("Suggested shortcuts", detail: "Ready to use in one click.", symbol: "sparkles", selection: suggestion) {
                if let current, !ShortcutRules.suggestions.contains(current) {
                    Text("Custom").tag(Optional(current))
                    Divider()
                }
                ForEach(ShortcutRules.suggestions, id: \.self) { shortcut in
                    Text(label(for: shortcut)).tag(Optional(shortcut))
                }
            }
        }
        .onAppear {
            current = KeyboardShortcuts.getShortcut(for: name)
            message = current.map(ShortcutRules.check) ?? .ok
        }
        .onDisappear(perform: stopRecording)
    }

    @ViewBuilder
    private var keys: some View {
        if isRecording {
            if heldModifiers.isEmpty {
                Text("Press keys…").foregroundStyle(Color.accentColor)
            } else {
                KeyCaps(caps: ShortcutRules.keyCaps(modifiers: heldModifiers) + ["…"], isLive: true)
            }
        } else if let current {
            KeyCaps(caps: ShortcutRules.keyCaps(current))
        } else {
            Text("None").foregroundStyle(.secondary)
        }
    }

    private var feedback: String {
        switch message {
        case .ok: isRecording ? "Hold ⌘, ⌃ or ⌥ and press a key. Esc cancels." : "Works in every app."
        case .warning(let text), .notAllowed(let text): text
        }
    }

    private var suggestion: Binding<KeyboardShortcuts.Shortcut?> {
        Binding(get: { current }, set: { if let chosen = $0 { apply(chosen) } })
    }

    private func label(for shortcut: KeyboardShortcuts.Shortcut) -> String {
        let keys = ShortcutRules.keyCaps(shortcut).joined()
        if shortcut == name.defaultShortcut { return "\(keys)  Recommended" }
        if case .warning = ShortcutRules.check(shortcut) { return "\(keys)  Used by some apps" }
        return keys
    }

    // MARK: Recording

    private func startRecording() {
        // So pressing the current shortcut records it instead of opening the panel.
        KeyboardShortcuts.disable(name)
        isRecording = true
        heldModifiers = []
        message = .ok
        listener.start { event in
            switch event.type {
            case .flagsChanged:
                heldModifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
            case .keyDown:
                if event.keyCode == 53, heldModifiers.isEmpty { // Esc
                    stopRecording()
                } else if let shortcut = KeyboardShortcuts.Shortcut(event: event) {
                    if case .notAllowed = ShortcutRules.check(shortcut) {
                        message = ShortcutRules.check(shortcut)
                        NSSound.beep()
                    } else {
                        apply(shortcut)
                    }
                }
            default:
                break
            }
        }
    }

    private func stopRecording() {
        guard isRecording else { return }
        listener.stop()
        isRecording = false
        heldModifiers = []
        KeyboardShortcuts.enable(name)
        if case .notAllowed = message { message = current.map(ShortcutRules.check) ?? .ok }
    }

    private func apply(_ shortcut: KeyboardShortcuts.Shortcut) {
        KeyboardShortcuts.setShortcut(shortcut, for: name)
        current = shortcut
        message = ShortcutRules.check(shortcut)
        stopRecording()
    }
}

/// Swallows key presses in PasteBack's own windows while recording.
@MainActor
private final class KeyListener {
    private var monitor: Any?

    func start(_ handle: @escaping (NSEvent) -> Void) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            handle(event)
            return nil
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

/// A row of key caps, like ⌃ ⌘ V.
struct KeyCaps: View {
    let caps: [String]
    var isLive = false
    var size: CGFloat = 11

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(caps.enumerated()), id: \.offset) { _, cap in
                Text(cap)
                    .font(.system(size: size, weight: .semibold, design: .rounded))
                    .foregroundStyle(isLive ? Color.accentColor : .primary)
                    .frame(minWidth: size * 2, minHeight: size * 2)
                    .padding(.horizontal, cap.count > 1 && cap != "…" ? 6 : 0)
                    .background(
                        RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                            .fill(.background)
                            .shadow(color: .black.opacity(0.18), radius: 0, y: 1)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.42, style: .continuous)
                            .strokeBorder(.primary.opacity(0.15), lineWidth: 0.5)
                    )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(caps.joined(separator: " "))
    }
}
