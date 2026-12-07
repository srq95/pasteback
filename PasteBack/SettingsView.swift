import ApplicationServices
import KeyboardShortcuts
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let history: HistoryStore

    @AppStorage(Appearance.storageKey) private var appearance = Appearance.default
    @AppStorage(Preference.pasteDirectly) private var pasteDirectly = true
    @AppStorage(HistoryStore.limitKey) private var limit = HistoryStore.defaultLimit
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var canPaste = AXIsProcessTrusted()
    @State private var confirmClear = false

    var body: some View {
        Form {
            general
            appearanceSection
            shortcut
            privacy
            about
        }
        .formStyle(.grouped)
        .frame(width: 500)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { canPaste = AXIsProcessTrusted() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            canPaste = AXIsProcessTrusted()
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    // MARK: Sections

    private var general: some View {
        Section("General") {
            Toggle(isOn: $launchAtLogin) {
                SettingLabel("Open at login", symbol: "power", color: .gray)
            }
            .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }

            Toggle(isOn: $pasteDirectly) {
                SettingLabel(
                    "Paste directly",
                    detail: "Choosing an item pastes it into the app you're using. When off, it's only copied.",
                    symbol: "arrow.down.doc", color: .blue
                )
            }

            Picker(selection: $limit) {
                ForEach(HistoryStore.limitOptions, id: \.self) { Text("\($0) items").tag($0) }
            } label: {
                SettingLabel("Keep", detail: "Pinned items are always kept.", symbol: "clock.arrow.circlepath", color: .purple)
            }
            .onChange(of: limit) { _, newValue in history.limit = newValue }
        }
    }

    private var appearanceSection: some View {
        Section {
            HStack(spacing: 14) {
                ForEach(Appearance.allCases) { option in
                    AppearanceTile(
                        option: option,
                        isSelected: appearance.effective() == option,
                        isAvailable: option != .liquidGlass || Appearance.isGlassAvailable
                    ) { appearance = option }
                }
            }
            .padding(.vertical, 6)
        } header: {
            Text("Appearance")
        } footer: {
            if !Appearance.isGlassAvailable {
                Text("Liquid Glass needs macOS 26 or later.").foregroundStyle(.secondary)
            }
        }
    }

    private var shortcut: some View {
        Section {
            LabeledContent {
                HStack(spacing: 8) {
                    KeyboardShortcuts.Recorder(for: .showHistory)
                    if KeyboardShortcuts.getShortcut(for: .showHistory) != KeyboardShortcuts.Name.showHistory.defaultShortcut {
                        Button {
                            KeyboardShortcuts.reset(.showHistory)
                        } label: {
                            Image(systemName: "arrow.uturn.backward")
                        }
                        .buttonStyle(.borderless)
                        .help("Restore ⌃⌘V")
                    }
                }
            } label: {
                SettingLabel("Open clipboard history", symbol: "keyboard", color: .indigo)
            }
        } header: {
            Text("Shortcut")
        } footer: {
            Text("In the panel: ↩ pastes, ⇧↩ pastes as plain text, 1–9 paste instantly, P pins, ⌫ deletes. Cmd+Shift+V can be used too, but other apps then lose “Paste and Match Style”.")
                .foregroundStyle(.secondary)
        }
    }

    private var privacy: some View {
        Section("Privacy") {
            LabeledContent {
                if canPaste {
                    Label("Allowed", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .labelStyle(.titleAndIcon)
                } else {
                    Button("Allow…") { openAccessibilitySettings() }
                }
            } label: {
                SettingLabel(
                    "Paste permission",
                    detail: "Accessibility access lets PasteBack press ⌘V for you.",
                    symbol: "hand.raised", color: .orange
                )
            }

            LabeledContent {
                Button("Clear History…", role: .destructive) { confirmClear = true }
                    .disabled(!history.items.contains { !$0.isPinned })
            } label: {
                SettingLabel(
                    "History",
                    detail: "Passwords from password managers are never saved. History stays on this Mac and is left out of backups.",
                    symbol: "lock", color: .green
                )
            }
            .confirmationDialog("Clear your clipboard history?", isPresented: $confirmClear) {
                Button("Clear History", role: .destructive) { history.clear() }
            } message: {
                Text("Pinned items are kept. This can't be undone.")
            }
        }
    }

    private var about: some View {
        Section {
            HStack {
                Text("PasteBack \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                Spacer()
                Text("Free and open source · MIT License")
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: Actions

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private func openAccessibilitySettings() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// A System Settings–style label: colored icon tile, title, optional detail.
private struct SettingLabel: View {
    let title: String
    let detail: String?
    let symbol: String
    let color: Color

    init(_ title: String, detail: String? = nil, symbol: String, color: Color) {
        self.title = title
        self.detail = detail
        self.symbol = symbol
        self.color = color
    }

    var body: some View {
        HStack(alignment: detail == nil ? .center : .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(color.gradient)
                .frame(width: 22, height: 22)
                .overlay {
                    Image(systemName: symbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail {
                    Text(detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// A selectable preview of an appearance.
private struct AppearanceTile: View {
    let option: Appearance
    let isSelected: Bool
    let isAvailable: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(spacing: 8) {
                preview
                    .frame(height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isSelected ? Color.accentColor : .primary.opacity(0.12), lineWidth: isSelected ? 2.5 : 0.5)
                    )
                HStack(spacing: 5) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    Text(option.title).font(.system(size: 12, weight: .medium))
                }
                Text(option == .liquidGlass ? "Translucent, picks up the colors behind it" : "Frosted and calm, easier to read")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable)
        .opacity(isAvailable ? 1 : 0.45)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// A tiny panel over a colorful backdrop.
    private var preview: some View {
        ZStack {
            LinearGradient(colors: [.pink, .orange, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(.blue.opacity(0.7)).frame(width: 60).offset(x: 40, y: 22)

            VStack(alignment: .leading, spacing: 5) {
                ForEach(0..<3) { index in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(index == 0 ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.12)))
                        .frame(height: 11)
                }
            }
            .padding(9)
            .frame(width: 110)
            .surface(option, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}
