import AppKit
import SwiftUI

/// PasteBack's Settings window. Managed here rather than as a SwiftUI
/// Settings scene so it can be opened from anywhere (including relaunching
/// PasteBack when its menu bar icon is hidden) and freed when closed.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    /// The one Settings window, for places with no direct reference to it.
    static var shared: SettingsWindowController?

    private let makeContent: () -> NSViewController
    private var window: NSWindow?

    init<Content: View>(content: @escaping () -> Content) {
        self.makeContent = {
            let controller = NSHostingController(rootView: content())
            // The window follows the content's size (Settings caps its height).
            controller.sizingOptions = [.minSize, .maxSize, .preferredContentSize]
            return controller
        }
    }

    func show() {
        if window == nil {
            let window = NSWindow(contentViewController: makeContent())
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.title = "PasteBack Settings"
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.window = window
        }
        NSApplication.shared.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    var isOpen: Bool { window?.isVisible ?? false }

    func windowWillClose(_ notification: Notification) {
        // Free the whole Settings UI once it's closed.
        DispatchQueue.main.async {
            self.window = nil
            MemoryRelief.returnUnusedMemory()
        }
    }
}

/// Opening PasteBack again (from Applications or Spotlight) shows Settings:
/// the way back in when the menu bar icon is hidden.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainActor.assumeIsolated { SettingsWindowController.shared?.show() }
        return false
    }
}
