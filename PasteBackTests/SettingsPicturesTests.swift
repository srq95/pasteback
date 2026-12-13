import AppKit
import SwiftUI
import Testing
@testable import PasteBack

/// Writes a picture of every Settings tab, full height, for a look (only when
/// asked, with PASTEBACK_SETTINGS=folder).
@MainActor
struct SettingsPicturesTests {
    nonisolated static let folder = ProcessInfo.processInfo.environment["PASTEBACK_SETTINGS"]

    @Test(.enabled(if: folder != nil))
    func pictures() async throws {
        let history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true))
        history.add("Sample")
        for tab in SettingsTab.allCases {
            let view = SettingsView(history: history, excluded: ExcludedApps(), forgetting: ForgetScheduler(history: history), initialTab: tab)
            let hosting = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
            let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 540, height: 1150), styleMask: [.titled], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = hosting
            window.orderFrontRegardless()
            try await Task.sleep(for: .milliseconds(700))
            let rep = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
            hosting.cacheDisplay(in: hosting.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(Self.folder!)/set-\(tab).png"))
            window.close()
        }
    }
}
