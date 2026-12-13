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
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    ForEach(SettingsTab.allCases) { item in
                        SettingsTabButton(tab: item, isSelected: tab == item) { tab = item }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Divider()
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tabBarHeight = $0 }

            // The window fits each tab's content, up to `maxContentHeight`;
            // anything taller scrolls. It can also be dragged shorter.
            ScrollView {
                tabContent
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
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
    @State private var tabBarHeight: CGFloat = 0
    @State private var windowRef = WeakWindow()
    private var window: NSWindow? { windowRef.window }

    private var fittedHeight: CGFloat {
        min(max(contentHeight, Self.minContentHeight), Self.maxContentHeight)
    }

    /// Grows or shrinks the window to fit the open tab, keeping its top edge
    /// in place. Sets the exact height rather than adding the difference: while
    /// opening, macOS can briefly make the window just its title bar, and about
    /// one opening in twenty ended up far too short.
    private func fitWindow(animated: Bool = true) {
        guard let window, contentHeight > 0, tabBarHeight > 0 else { return }
        WindowFit.fit(window, contentHeight: tabBarHeight + fittedHeight, animate: animated && window.isVisible)
    }

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .general: GeneralTab()
        case .appearance: AppearanceTab()
        case .shortcuts: ShortcutsTab()
        case .history: HistoryTab(history: history, forgetting: forgetting)
        case .privacy: PrivacyTab(excluded: excluded)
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
    case general, appearance, shortcuts, history, privacy, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .shortcuts: "Shortcuts"
        case .history: "History"
        case .privacy: "Privacy"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "paintpalette"
        case .shortcuts: "keyboard"
        case .history: "clock"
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
