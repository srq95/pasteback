import ApplicationServices
import ServiceManagement
import SwiftUI

// MARK: - General

struct GeneralTab: View {
    @AppStorage(Preference.pasteDirectly) private var pasteDirectly = true
    @AppStorage(PanelPosition.storageKey) private var panelPosition = PanelPosition.default
    @AppStorage(Preference.showInMenuBar) private var showInMenuBar = true
    @AppStorage(Preference.saveMemoryWhenIdle) private var saveMemoryWhenIdle = true
    @State private var checkForUpdates = Updates.shared?.checksAutomatically ?? true
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        SettingsForm {
            Section("Clipboard panel") {
                SettingPicker("Open at", detail: "Uses the mouse if an app doesn't share its cursor.",
                              symbol: "character.cursor.ibeam", selection: $panelPosition) {
                    ForEach(PanelPosition.allCases) { Text($0.title).tag($0) }
                }
                SettingToggle("Paste directly", detail: "When off, choosing an item only copies it.",
                              symbol: "arrow.down.doc", isOn: $pasteDirectly)
            }

            Section("PasteBack") {
                SettingToggle("Open at login", symbol: "power", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
                SettingToggle("Show in menu bar", detail: "When hidden, open PasteBack again to see Settings.",
                              symbol: "menubar.rectangle", isOn: $showInMenuBar)
                SettingToggle("Save memory when idle", detail: "Frees memory a few minutes after you last used it.",
                              symbol: "memorychip", isOn: $saveMemoryWhenIdle)
                SettingToggle("Check for updates automatically", detail: "Once a day. You choose whether to install.",
                              symbol: "arrow.down.circle", isOn: $checkForUpdates)
                    .onChange(of: checkForUpdates) { _, on in Updates.shared?.checksAutomatically = on }
            }
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

// MARK: - Appearance

struct AppearanceTab: View {
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.default

    var body: some View {
        // Read here, not inside ForEach: there, SwiftUI missed the change back
        // to Liquid Glass and the tiles kept showing Classic as selected.
        let selected = appearance.effective()
        SettingsForm {
            // The one choice shown as pictures: the look is what you're choosing.
            Section(Appearance.isGlassAvailable ? "Panel and menu style" : "Panel and menu style (Liquid Glass needs macOS 26)") {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(Appearance.allCases) { option in
                        AppearanceTile(
                            option: option,
                            isSelected: selected == option,
                            isAvailable: option != .liquidGlass || Appearance.isGlassAvailable
                        ) { appearance = option }
                    }
                }
                .padding(.vertical, 8)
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
                    .frame(height: 110)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(isSelected ? Color.accentColor : .primary.opacity(0.12), lineWidth: isSelected ? 2.5 : 0.5)
                    )
                HStack(spacing: 5) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    Text(option.title)
                }
                Text(option == .liquidGlass ? "Shows the colors behind it" : "Frosted and easier to read")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .top)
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
            Circle().fill(.blue.opacity(0.7)).frame(width: 64).offset(x: 46, y: 26)

            VStack(alignment: .leading, spacing: 5) {
                ForEach(0..<3) { index in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(index == 0 ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.12)))
                        .frame(height: 12)
                }
            }
            .padding(10)
            .frame(width: 120)
            .surface(option, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
    }
}

// MARK: - Shortcuts

struct ShortcutsTab: View {
    private struct PanelKey: Identifiable {
        let action: String
        var detail: String?
        let symbol: String
        let caps: [String]
        var id: String { action }
    }

    private let panelKeys = [
        PanelKey(action: "Paste", symbol: "doc.on.clipboard", caps: ["↩"]),
        PanelKey(action: "Paste as plain text", symbol: "textformat", caps: ["⇧", "↩"]),
        PanelKey(action: "Paste by number", symbol: "number", caps: ["⌘", "1–9"]),
        PanelKey(action: "Move up and down", symbol: "arrow.up.arrow.down", caps: ["↑", "↓"]),
        PanelKey(action: "Search", symbol: "magnifyingglass", caps: ["A–Z"]),
        PanelKey(action: "Pin or unpin", symbol: "pin", caps: ["⌘", "P"]),
        PanelKey(action: "Preview", symbol: "eye", caps: ["⌘", "Y"]),
        PanelKey(action: "Delete", detail: "⌘⌫ while searching.", symbol: "trash", caps: ["⌫"]),
        PanelKey(action: "Clear search or close", symbol: "xmark", caps: ["esc"]),
    ]

    var body: some View {
        SettingsForm {
            Section("Open clipboard history") {
                ShortcutRecorder(name: .showHistory)
            }
            Section("In the clipboard panel") {
                ForEach(panelKeys) { key in
                    SettingRow(key.action, detail: key.detail, symbol: key.symbol) { KeyCaps(caps: key.caps) }
                }
            }
        }
    }
}

// MARK: - History

struct HistoryTab: View {
    let history: HistoryStore
    let forgetting: ForgetScheduler

    @AppStorage(HistoryStore.limitKey) private var limit = HistoryStore.defaultLimit
    @AppStorage(ForgetWhen.storageKey) private var forgetWhen = ForgetWhen.default
    @AppStorage(MaxAge.storageKey) private var maxAge = MaxAge.default
    @AppStorage(ForgetScheduler.forgetPinnedKey) private var forgetPinned = false
    @State private var confirmClear = false

    var body: some View {
        SettingsForm {
            Section("Size") {
                SettingPicker("Keep", detail: "Pinned items are extra and always kept.",
                              symbol: "tray.full", selection: $limit) {
                    ForEach(HistoryStore.limitOptions, id: \.self) { Text("\($0) items").tag($0) }
                }
                .onChange(of: limit) { _, newValue in history.limit = newValue }
            }

            Section("Erase automatically") {
                SettingPicker("Erase everything",
                              detail: forgetWhen == .shutdown ? "Also after logging out or a power cut." : nil,
                              symbol: "clock.arrow.circlepath", selection: $forgetWhen) {
                    ForEach(ForgetWhen.allCases) { Text($0.title).tag($0) }
                }
                SettingPicker("Erase items older than", symbol: "calendar", selection: $maxAge) {
                    ForEach(MaxAge.allCases) { Text($0.title).tag($0) }
                }
                .onChange(of: maxAge) { _, _ in forgetting.removeExpired() }
                SettingToggle("Include pinned items", detail: "When off, automatic erasing keeps them.",
                              symbol: "pin", isOn: $forgetPinned)
            }

            Section("Erase now") {
                SettingRow("Clear history", detail: "Keeps pinned items. Can't be undone.", symbol: "trash", isDestructive: true) {
                    Button("Clear…", role: .destructive) { confirmClear = true }
                        .disabled(!history.items.contains { !$0.isPinned })
                }
                .confirmationDialog("Clear your clipboard history?", isPresented: $confirmClear) {
                    Button("Clear History", role: .destructive) { history.clear() }
                } message: {
                    Text("Pinned items are kept. This can't be undone.")
                }
            }
        }
    }
}

// MARK: - Privacy

struct PrivacyTab: View {
    let excluded: ExcludedApps

    @AppStorage(PrivateCopy.storageKey) private var skipPrivateBrowsing = true
    @State private var isTrusted = AXIsProcessTrusted()

    var body: some View {
        SettingsForm {
            Section("Permission") {
                SettingRow("Accessibility", detail: "To paste for you and find your typing cursor.", symbol: "accessibility") {
                    if isTrusted {
                        SettingStatus("Allowed")
                    } else {
                        Button("Allow…", action: openAccessibilitySettings)
                    }
                }
            }

            Section("Never saved") {
                if PrivateCopy.isSupported {
                    SettingToggle("Private browsing", detail: "Copies from Incognito and private windows.",
                                  symbol: "eyeglasses", isOn: $skipPrivateBrowsing)
                }
                SettingRow("Secret copies", detail: "What password managers mark as secret.", symbol: "key") {
                    SettingStatus("Always on")
                }
            }

            ExcludedAppsSection(excluded: excluded)

            Section("Your data") {
                SettingRow("Stays on this Mac", detail: "Never sent anywhere, and left out of backups.", symbol: "internaldrive") {
                    SettingStatus("Always on")
                }
            }
        }
        .onAppear { isTrusted = AXIsProcessTrusted() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            isTrusted = AXIsProcessTrusted()
        }
    }

    private func openAccessibilitySettings() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

private struct ExcludedAppsSection: View {
    let excluded: ExcludedApps

    var body: some View {
        Section("Excluded apps") {
            SettingRow("Never save copies from", detail: "Good for password managers and banking apps.", symbol: "nosign") {
                Button("Add App…", action: chooseApps)
            }
            ForEach(excluded.ids, id: \.self) { id in
                SettingRow(name(id), icon: { AppIcon(bundleID: id) }) {
                    Button("Remove") { excluded.remove(id) }
                        .accessibilityLabel("Stop excluding \(name(id))")
                }
            }
            ForEach(excluded.suggestions(), id: \.self) { id in
                SettingRow(name(id), detail: "Suggested", icon: { AppIcon(bundleID: id) }) {
                    Button("Exclude") { excluded.add(id) }
                        .accessibilityLabel("Exclude \(name(id))")
                }
            }
        }
    }

    private func name(_ id: String) -> String { SourceApps.info(for: id)?.name ?? id }

    private func chooseApps() {
        let openPanel = NSOpenPanel()
        openPanel.title = "Choose apps to exclude"
        openPanel.prompt = "Exclude"
        openPanel.allowedContentTypes = [.application]
        openPanel.allowsMultipleSelection = true
        openPanel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard openPanel.runModal() == .OK else { return }
        for url in openPanel.urls {
            if let id = Bundle(url: url)?.bundleIdentifier { excluded.add(id) }
        }
    }
}

private struct AppIcon: View {
    let bundleID: String

    var body: some View {
        if let icon = SourceApps.info(for: bundleID)?.icon {
            Image(nsImage: icon).resizable().interpolation(.high)
        } else {
            SettingIcon(symbol: "app.dashed")
        }
    }
}

// MARK: - About

struct AboutTab: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 88, height: 88)
                    .accessibilityHidden(true)
                VStack(spacing: 4) {
                    Text("PasteBack").font(.system(size: 20, weight: .semibold))
                    Text("Version \(version)").foregroundStyle(.secondary)
                }
                Button("Check for Updates…") { Updates.shared?.checkForUpdates() }
                    .controlSize(.large)
                    .padding(.top, 6)
            }
            .padding(.top, 24)

            SettingsForm {
                Section("Links") {
                    link("Website", symbol: "globe", to: "https://srq95.github.io/pasteback/")
                    link("Source code", detail: "Free and open source, MIT License.",
                         symbol: "chevron.left.forwardslash.chevron.right", to: "https://github.com/srq95/pasteback")
                }
            }
        }
    }

    private func link(_ title: String, detail: String? = nil, symbol: String, to address: String) -> some View {
        SettingRow(title, detail: detail, symbol: symbol) {
            Button("Open") { if let url = URL(string: address) { NSWorkspace.shared.open(url) } }
                .accessibilityLabel("Open \(title)")
        }
    }
}
