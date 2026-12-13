import ApplicationServices
import KeyboardShortcuts
import ServiceManagement
import SwiftUI

/// PasteBack's Settings window: one tab per topic.
///
/// The tab bar is drawn here rather than with the system's, because system
/// tabs size to their labels and can't be made equal.
struct SettingsView: View {
    let history: HistoryStore
    let excluded: ExcludedApps
    let forgetting: ForgetScheduler
    @Bindable private var navigation: SettingsNavigation
    private var tab: SettingsTab {
        get { navigation.tab }
        nonmutating set { navigation.tab = newValue }
    }

    init(
        history: HistoryStore, excluded: ExcludedApps, forgetting: ForgetScheduler,
        initialTab: SettingsTab = .general, navigation: SettingsNavigation? = nil
    ) {
        self.history = history
        self.excluded = excluded
        self.forgetting = forgetting
        self.navigation = navigation ?? SettingsNavigation(tab: initialTab)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(SettingsTab.allCases) { item in
                    SettingsTabButton(tab: item, isSelected: tab == item) { tab = item }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 10)

            Divider()

            // The window fits each tab's content, up to `maxContentHeight`;
            // anything taller scrolls. It can also be dragged shorter.
            ScrollView {
                tabContent
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { visibleHeight = $0 }
            .frame(
                minHeight: Self.minContentHeight,
                idealHeight: fittedHeight,
                maxHeight: Self.maxContentHeight
            )
        }
        .background(WindowAccessor { found in
            // Fit as soon as the window is known: the first measurement can
            // arrive before it, and the window would stay at its minimum.
            guard window !== found else { return }
            windowRef.window = found
            fitWindow(animated: false)
        })
        // Fit once the new tab has been measured. (Fitting on the tab change
        // itself would use the previous tab's height, then correct it: a
        // visible jump.)
        .onChange(of: contentHeight) { _, _ in fitWindow() }
        .frame(width: 540)
        .navigationTitle(tab.title)
    }

    /// Tallest the content area gets: fits a 13-inch laptop screen.
    static let maxContentHeight: CGFloat = 640
    /// Shortest you can drag it to.
    static let minContentHeight: CGFloat = 180

    @State private var contentHeight: CGFloat = 0
    @State private var visibleHeight: CGFloat = 0
    @State private var windowRef = WeakWindow()
    private var window: NSWindow? { windowRef.window }

    private var fittedHeight: CGFloat {
        min(max(contentHeight, Self.minContentHeight), Self.maxContentHeight)
    }

    /// Grows or shrinks the window to fit the open tab, keeping its top edge
    /// in place.
    private func fitWindow(animated: Bool = true) {
        guard let window, contentHeight > 0, visibleHeight > 0 else { return }
        WindowFit.resize(window, by: fittedHeight - visibleHeight, animate: animated && window.isVisible)
    }

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .general: GeneralTab(history: history)
        case .appearance: AppearanceTab()
        case .shortcuts: ShortcutsTab()
        case .privacy: PrivacyTab(history: history, excluded: excluded, forgetting: forgetting)
        case .about: AboutTab()
        }
    }
}

/// Which Settings tab is open (shared so tests can switch tabs).
@MainActor
@Observable
final class SettingsNavigation {
    var tab: SettingsTab
    init(tab: SettingsTab = .general) { self.tab = tab }
}

enum SettingsTab: String, CaseIterable, Identifiable {
    case general, appearance, shortcuts, privacy, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .shortcuts: "Shortcuts"
        case .privacy: "Privacy"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "paintpalette"
        case .shortcuts: "keyboard"
        case .privacy: "hand.raised"
        case .about: "info.circle"
        }
    }
}

/// One tab: icon over label, all the same width.
private struct SettingsTabButton: View {
    let tab: SettingsTab
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: isSelected ? tab.symbol + ".fill" : tab.symbol)
                    .font(.system(size: 17, weight: .regular))
                    .frame(height: 22)
                Text(tab.title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
            }
            .foregroundStyle(isSelected ? Color.accentColor : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? AnyShapeStyle(Color.accentColor.opacity(0.13))
                                     : AnyShapeStyle(.primary.opacity(isHovered ? 0.06 : 0)))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

// MARK: - General

private struct GeneralTab: View {
    let history: HistoryStore

    @AppStorage(Preference.pasteDirectly) private var pasteDirectly = true
    @AppStorage(PanelPosition.storageKey) private var panelPosition = PanelPosition.default
    @AppStorage(Preference.showInMenuBar) private var showInMenuBar = true
    @AppStorage(Preference.saveMemoryWhenIdle) private var saveMemoryWhenIdle = true
    @State private var checkForUpdates = Updates.shared?.checksAutomatically ?? true
    @AppStorage(HistoryStore.limitKey) private var limit = HistoryStore.defaultLimit
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $launchAtLogin) {
                    SettingLabel("Open at login", detail: "Start PasteBack when you log in, so your copies are always there.", symbol: "power", color: .gray)
                }
                .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }

                Toggle(isOn: $pasteDirectly) {
                    SettingLabel(
                        "Paste directly",
                        detail: "Choosing an item pastes it into the app you're using. When off, it's only copied.",
                        symbol: "arrow.down.doc", color: .blue
                    )
                }

                VStack(alignment: .leading, spacing: 10) {
                    SettingLabel(
                        "Open panel at",
                        detail: panelPosition == .caret ? "Uses the mouse pointer in apps that don't share the cursor's position." : nil,
                        symbol: "character.cursor.ibeam", color: .orange
                    )
                    Picker("Open panel at", selection: $panelPosition) {
                        ForEach(PanelPosition.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .padding(.leading, 32)
                }
            }

            Section {
                Toggle(isOn: $showInMenuBar) {
                    SettingLabel(
                        "Show in menu bar",
                        detail: "When hidden, open PasteBack again from Applications to see Settings.",
                        symbol: "menubar.rectangle", color: .blue
                    )
                }
                Toggle(isOn: $checkForUpdates) {
                    SettingLabel(
                        "Check for updates automatically",
                        detail: "Once a day. You choose whether to install.",
                        symbol: "arrow.down.circle", color: .indigo
                    )
                }
                .onChange(of: checkForUpdates) { _, on in Updates.shared?.checksAutomatically = on }
                Toggle(isOn: $saveMemoryWhenIdle) {
                    SettingLabel(
                        "Save memory when idle",
                        detail: "Frees memory a few minutes after you last used PasteBack. The panel still opens instantly.",
                        symbol: "memorychip", color: .teal
                    )
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 10) {
                    SettingLabel("Keep in history", detail: "Older items are removed. Pinned items are always kept.", symbol: "clock.arrow.circlepath", color: .purple)
                    Picker("Keep in history", selection: $limit) {
                        ForEach(HistoryStore.limitOptions, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .padding(.leading, 32)
                }
                .onChange(of: limit) { _, newValue in history.limit = newValue }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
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

private struct AppearanceTab: View {
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.default

    var body: some View {
        Form {
            Section {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(Appearance.allCases) { option in
                        AppearanceTile(
                            option: option,
                            isSelected: appearance.effective() == option,
                            isAvailable: option != .liquidGlass || Appearance.isGlassAvailable
                        ) { appearance = option }
                    }
                }
                .padding(.vertical, 8)
            } header: {
                Text("Style of the clipboard panel and menu")
            } footer: {
                if !Appearance.isGlassAvailable {
                    Text("Liquid Glass needs macOS 26 or later.").foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Shortcuts

private struct ShortcutsTab: View {
    private let panelKeys: [(caps: [String], action: String)] = [
        (["↩"], "Paste"),
        (["⇧", "↩"], "Paste as plain text"),
        (["⌘", "1–9"], "Paste that item instantly"),
        (["↑", "↓"], "Move the highlight"),
        (["⌘", "P"], "Pin or unpin"),
        (["⌫"], "Delete the item (⌘⌫ while searching)"),
        (["⌘", "Y"], "Preview in full"),
        (["esc"], "Clear the search, then close"),
        (["A–Z"], "Just type to search"),
    ]

    var body: some View {
        Form {
            Section("Open clipboard history") {
                ShortcutRecorder(name: .showHistory)
                    .padding(.vertical, 4)
            }

            Section("In the clipboard panel") {
                ForEach(panelKeys, id: \.action) { key in
                    HStack {
                        Text(key.action)
                        Spacer()
                        KeyCaps(caps: key.caps, size: 11)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Privacy

private struct PrivacyTab: View {
    let history: HistoryStore
    let excluded: ExcludedApps
    let forgetting: ForgetScheduler

    @AppStorage(PrivateCopy.storageKey) private var skipPrivateBrowsing = true
    @State private var canPaste = AXIsProcessTrusted()
    @State private var confirmClear = false

    var body: some View {
        Form {
            Section("Permissions") {
                LabeledContent {
                    if canPaste {
                        Label("Allowed", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button("Allow…", action: openAccessibilitySettings)
                    }
                } label: {
                    SettingLabel("Paste for you", detail: "Accessibility access lets PasteBack press ⌘V in the app you're using.", symbol: "hand.raised", color: .orange)
                }
            }

            if PrivateCopy.isSupported {
                Section("Private browsing") {
                    Toggle(isOn: $skipPrivateBrowsing) {
                        SettingLabel(
                            "Skip private windows",
                            detail: "Copies made in Incognito and private browsing windows aren't saved.",
                            symbol: "eyeglasses", color: .indigo
                        )
                    }
                }
            }

            ForgetSection(forgetting: forgetting)

            ExcludedAppsSection(excluded: excluded)

            Section("What's kept") {
                InfoRow(symbol: "key.fill", color: .yellow, title: "Passwords aren't saved",
                        detail: "Copies that password managers mark as secret are always skipped.")
                InfoRow(symbol: "pause.fill", color: .orange, title: "Pause anytime",
                        detail: "Use the switch in the menu bar dropdown. Nothing copied while paused is saved.")
                InfoRow(symbol: "internaldrive", color: .green, title: "Stays on this Mac",
                        detail: "History is never sent anywhere and is left out of Time Machine and iCloud backups.")
            }

            Section {
                LabeledContent {
                    Button("Clear History…", role: .destructive) { confirmClear = true }
                        .disabled(!history.items.contains { !$0.isPinned })
                } label: {
                    SettingLabel("Clear history", detail: "Erases everything except pinned items, including from disk.", symbol: "trash", color: .red)
                }
                .confirmationDialog("Clear your clipboard history?", isPresented: $confirmClear) {
                    Button("Clear History", role: .destructive) { history.clear() }
                } message: {
                    Text("Pinned items are kept. This can't be undone.")
                }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { canPaste = AXIsProcessTrusted() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            canPaste = AXIsProcessTrusted()
        }
    }

    private func openAccessibilitySettings() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

// MARK: - About

private struct AboutTab: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 112, height: 112)
                .accessibilityHidden(true)

            VStack(spacing: 4) {
                Text("PasteBack").font(.system(size: 20, weight: .semibold))
                Text("Version \(version)").foregroundStyle(.secondary)
            }

            Button("Check for Updates…") { Updates.shared?.checkForUpdates() }
                .controlSize(.large)

            Text("Your clipboard history, a shortcut away.\nFree and open source under the MIT License.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .font(.callout)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}

// MARK: - Shared pieces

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

private struct InfoRow: View {
    let symbol: String
    let color: Color
    let title: String
    let detail: String

    var body: some View {
        SettingLabel(title, detail: detail, symbol: symbol, color: color)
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
                    Text(option.title).font(.system(size: 13, weight: .medium))
                }
                Text(option == .liquidGlass ? "Translucent, picks up the colors behind it" : "Frosted and calm, easier to read")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    // Same height for both tiles, however the text wraps.
                    .frame(maxWidth: .infinity, minHeight: 28, maxHeight: 28, alignment: .top)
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

// MARK: - Excluded apps

private struct ExcludedAppsSection: View {
    let excluded: ExcludedApps

    var body: some View {
        Section {
            if excluded.ids.isEmpty {
                Text("No apps excluded. Copies from every app are saved.")
                    .foregroundStyle(.secondary)
            }
            ForEach(excluded.ids, id: \.self) { id in
                HStack(spacing: 10) {
                    AppIcon(bundleID: id)
                    Text(SourceApps.info(for: id)?.name ?? id)
                    Spacer()
                    Button {
                        excluded.remove(id)
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Save copies from this app again")
                    .accessibilityLabel("Stop excluding \(SourceApps.info(for: id)?.name ?? id)")
                }
            }

            let suggestions = excluded.suggestions()
            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Suggested: password managers on this Mac")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    FlowingButtons(ids: suggestions) { excluded.add($0) }
                }
                .padding(.vertical, 2)
            }

            HStack {
                Spacer()
                Button {
                    chooseApps()
                } label: {
                    Label("Add App…", systemImage: "plus")
                }
            }
        } header: {
            Text("Never save copies from")
        } footer: {
            Text("Useful for password managers, banking apps, or anything private.")
                .foregroundStyle(.secondary)
        }
    }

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
        Group {
            if let icon = SourceApps.info(for: bundleID)?.icon {
                Image(nsImage: icon).resizable().interpolation(.high)
            } else {
                Image(systemName: "app.dashed").foregroundStyle(.secondary)
            }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}

/// Suggestion chips: app icon and name, click to exclude.
private struct FlowingButtons: View {
    let ids: [String]
    let add: (String) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(ids, id: \.self) { id in
                Button {
                    add(id)
                } label: {
                    HStack(spacing: 6) {
                        AppIcon(bundleID: id).frame(width: 16, height: 16)
                        Text(SourceApps.info(for: id)?.name ?? id).font(.system(size: 12))
                        Image(systemName: "plus").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(.primary.opacity(0.06)))
                    .overlay(Capsule().strokeBorder(.primary.opacity(0.1), lineWidth: 0.5))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Forget

private struct ForgetSection: View {
    let forgetting: ForgetScheduler

    @AppStorage(ForgetWhen.storageKey) private var forgetWhen = ForgetWhen.default
    @AppStorage(MaxAge.storageKey) private var maxAge = MaxAge.default
    @AppStorage(ForgetScheduler.forgetPinnedKey) private var forgetPinned = false

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                SettingLabel("Forget everything", detail: "Erase the history automatically.", symbol: "power.circle", color: .indigo)
                Picker("Forget everything", selection: $forgetWhen) {
                    ForEach(ForgetWhen.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
                .padding(.leading, 32)
            }

            Picker(selection: $maxAge) {
                ForEach(MaxAge.allCases) { Text($0.title).tag($0) }
            } label: {
                SettingLabel("Remove items older than", symbol: "calendar.badge.clock", color: .teal)
            }
            .onChange(of: maxAge) { _, _ in forgetting.removeExpired() }

            Toggle(isOn: $forgetPinned) {
                SettingLabel("Forget pinned items too", detail: "Off: pinned items are kept, as with Clear History.", symbol: "pin", color: .pink)
            }
        } header: {
            Text("Forget history")
        } footer: {
            if forgetWhen == .shutdown {
                Text("Also applies after logging out, a power cut or a forced restart.")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
