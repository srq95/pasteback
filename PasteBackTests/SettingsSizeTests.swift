import AppKit
import SwiftUI
import Testing
@testable import PasteBack

/// The Settings window never grows past its maximum height, whichever tab is open.
@MainActor
struct SettingsSizeTests {
    @Test(arguments: SettingsTab.allCases)
    func everyTabFitsUnderTheMaximumHeight(tab: SettingsTab) throws {
        let history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true))
        let view = SettingsView(
            history: history, excluded: ExcludedApps(defaults: try #require(UserDefaults(suiteName: UUID().uuidString))),
            forgetting: ForgetScheduler(history: history), initialTab: tab
        )
        let size = NSHostingView(rootView: view).fittingSize
        print("Settings tab \(tab.title): \(Int(size.width)) × \(Int(size.height))")

        #expect(size.height <= SettingsView.maxContentHeight + 90) // plus the tab bar
        #expect(size.height > 150)
    }
}
