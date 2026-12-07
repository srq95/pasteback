import AppKit
import SwiftUI
import Testing
@testable import PasteBack

/// In a real window, Settings fits each tab's content, never taller than the maximum.
@MainActor
struct SettingsSizeTests {
    @Test(arguments: SettingsTab.allCases)
    func windowFitsTheTabUpToTheMaximum(tab: SettingsTab) async throws {
        let history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true))
        let view = SettingsView(
            history: history,
            excluded: ExcludedApps(defaults: try #require(UserDefaults(suiteName: UUID().uuidString))),
            forgetting: ForgetScheduler(history: history), initialTab: tab
        )
        let controller = NSHostingController(rootView: view)
        controller.sizingOptions = [.minSize, .maxSize, .preferredContentSize]
        let window = NSWindow(contentViewController: controller)
        window.styleMask = [.titled, .closable, .resizable]
        window.setFrameOrigin(NSPoint(x: 100, y: 100))
        window.orderFrontRegardless()
        defer { window.close() }

        try await Task.sleep(for: .seconds(1)) // layout, measuring and the fitting animation

        let height = window.contentLayoutRect.height
        print("Settings tab \(tab.title): content area \(Int(height)) pt tall")
        #expect(height <= SettingsView.maxContentHeight + 100) // plus the tab bar
        #expect(height >= SettingsView.minContentHeight)
    }
}
