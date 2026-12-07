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
            // Only minimum and maximum sizes come from SwiftUI. Settings fits
            // the window to each tab itself, keeping the top edge in place; if
            // the hosting controller also resized it (from the bottom edge),
            // the two would fight and the window would jump on tab changes.
            controller.sizingOptions = [.minSize, .maxSize]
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

    /// For tests.
    var currentWindow: NSWindow? { window }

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
    private var terminationSignal: DispatchSourceSignal?

    /// A plain `kill` (or a script stopping PasteBack) would end it at once,
    /// skipping the normal quit: "Forget when PasteBack quits" wouldn't run
    /// and a downloaded update wouldn't install. Treat it as a normal Quit.
    func applicationDidFinishLaunching(_ notification: Notification) {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { NSApplication.shared.terminate(nil) }
        source.resume()
        terminationSignal = source
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainActor.assumeIsolated { SettingsWindowController.shared?.show() }
        return false
    }
}
