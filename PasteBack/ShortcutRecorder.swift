import AppKit
import KeyboardShortcuts
import SwiftUI

/// Shows the shortcut as key caps. "Change…" listens for the next key
/// combination you press; quick picks set common choices in one click.
struct ShortcutRecorder: View {
    let name: KeyboardShortcuts.Name

    @State private var current: KeyboardShortcuts.Shortcut?
    @State private var isRecording = false
    @State private var heldModifiers: NSEvent.ModifierFlags = []
    @State private var message: ShortcutRules.Verdict = .ok
    @State private var listener = KeyListener()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            display
            feedback
            quickPicks
        }
        .onAppear {
            current = KeyboardShortcuts.getShortcut(for: name)
            message = current.map(ShortcutRules.check) ?? .ok
        }
        .onDisappear(perform: stopRecording)
    }

    // MARK: The big display

    private var display: some View {
        HStack(spacing: 12) {
            Group {
                if isRecording {
                    HStack(spacing: 6) {
                        if heldModifiers.isEmpty {
                            Text("Press the keys you want to use…")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Color.accentColor)
                        } else {
                            KeyCaps(caps: ShortcutRules.keyCaps(modifiers: heldModifiers) + ["…"], isLive: true)
                        }
                    }
                } else if let current {
                    KeyCaps(caps: ShortcutRules.keyCaps(current))
                } else {
                    Text("No shortcut").foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if isRecording {
                Button("Cancel", action: stopRecording)
                    .keyboardShortcut(.cancelAction)
            } else {
                Button("Change…", action: startRecording)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 58)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.primary.opacity(isRecording ? 0.06 : 0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isRecording ? Color.accentColor : .primary.opacity(0.1), lineWidth: isRecording ? 2 : 0.5)
        )
        .animation(.easeOut(duration: 0.15), value: isRecording)
    }

    @ViewBuilder
    private var feedback: some View {
        switch message {
        case .ok:
            if isRecording {
                Label("Hold ⌘, ⌃ or ⌥ and press a key. Esc cancels.", systemImage: "keyboard")
                    .foregroundStyle(.secondary)
            }
        case .warning(let text):
            Label(text, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        case .notAllowed(let text):
            Label(text, systemImage: "xmark.octagon.fill")
                .foregroundStyle(.red)
        }
    }

    private var quickPicks: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quick picks")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                ForEach(ShortcutRules.suggestions, id: \.self) { shortcut in
                    QuickPick(
                        shortcut: shortcut,
                        isRecommended: shortcut == name.defaultShortcut,
                        isSelected: shortcut == current
                    ) { apply(shortcut) }
                }
            }
        }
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
    var size: CGFloat = 15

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

/// A one-click shortcut choice.
private struct QuickPick: View {
    let shortcut: KeyboardShortcuts.Shortcut
    let isRecommended: Bool
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                KeyCaps(caps: ShortcutRules.keyCaps(shortcut), size: 11)
                Text(isRecommended ? "Recommended" : caption)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? AnyShapeStyle(Color.accentColor.opacity(0.12))
                                     : AnyShapeStyle(.primary.opacity(isHovered ? 0.07 : 0.035)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(ShortcutRules.keyCaps(shortcut).joined(separator: " "))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var caption: String {
        switch ShortcutRules.check(shortcut) {
        case .ok: "No conflicts"
        case .warning: "Has conflicts"
        case .notAllowed: "Not allowed"
        }
    }
}
