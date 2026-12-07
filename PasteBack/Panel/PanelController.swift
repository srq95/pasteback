import AppKit
import KeyboardShortcuts
import SwiftUI

extension KeyboardShortcuts.Name {
    /// Ctrl+Cmd+V by default. Cmd+Shift+V is avoided because many apps use it
    /// for "Paste and Match Style".
    static let showHistory = Self("showHistory", default: .init(.v, modifiers: [.command, .control]))
}

/// Shows and hides the history panel, and handles its keys.
@MainActor
final class PanelController {
    private let history: HistoryStore
    private let watcher: ClipboardWatcher
    private let paster = Paster()
    private let model = PanelModel()
    private lazy var panel = makePanel()

    init(history: HistoryStore, watcher: ClipboardWatcher) {
        self.history = history
        self.watcher = watcher
        _ = panel // build it now, so the first opening is as fast as the rest
        KeyboardShortcuts.onKeyDown(for: .showHistory) { [weak self] in
            self?.toggle()
        }
    }

    func toggle() {
        panel.isVisible ? hide() : show()
    }

    func show() {
        model.reset()
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        if let screen {
            panel.setFrameOrigin(PanelPlacement.origin(
                mouse: mouse, size: panel.frame.size, visibleFrame: screen.visibleFrame
            ))
        }
        // Take keyboard focus without activating PasteBack, so the app you
        // were using stays frontmost.
        panel.orderFrontRegardless()
        panel.makeKey()
    }

    func hide() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
    }

    private func choose(_ item: ClipItem) {
        hide()
        guard let content = history.content(of: item) else { return }
        watcher.write(content)
        // Without Accessibility permission this asks for it instead; the item
        // is on the clipboard either way, so Cmd+V still works.
        paster.paste()
    }

    private func handle(_ key: HistoryPanel.Key) {
        switch key {
        case .up: model.move(by: -1, count: history.items.count)
        case .down: model.move(by: 1, count: history.items.count)
        case .dismiss: hide()
        case .choose:
            if let index = model.selection, history.items.indices.contains(index) {
                choose(history.items[index])
            }
        }
    }

    private func makePanel() -> HistoryPanel {
        let view = HistoryPanelView(history: history, model: model) { [weak self] item in
            self?.choose(item)
        }
        let hosting = NSHostingView(rootView: view)
        hosting.frame.size = HistoryPanelView.size
        let panel = HistoryPanel(contentView: hosting)
        panel.onKey = { [weak self] in self?.handle($0) }
        panel.onResignKey = { [weak self] in self?.hide() }
        return panel
    }
}
