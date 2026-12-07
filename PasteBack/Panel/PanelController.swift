import AppKit
import KeyboardShortcuts
import SwiftUI

extension KeyboardShortcuts.Name {
    /// Ctrl+Cmd+V by default. Cmd+Shift+V is avoided because many apps use it
    /// for "Paste and Match Style".
    static let showHistory = Self("showHistory", default: .init(.v, modifiers: [.command, .control]))
}

/// Settings stored in UserDefaults.
enum Preference {
    /// When off, choosing an item only copies it; you press Cmd+V yourself.
    static let pasteDirectly = "pasteDirectly"
}

/// Shows and hides the history panel, and handles its keys.
@MainActor
final class PanelController {
    private let history: HistoryStore
    private let watcher: ClipboardWatcher
    private let paster = Paster()
    private let model = PanelModel()
    private lazy var panel = makePanel()
    private lazy var previewPanel = makePreviewPanel()

    init(history: HistoryStore, watcher: ClipboardWatcher) {
        self.history = history
        self.watcher = watcher
        UserDefaults.standard.register(defaults: [Preference.pasteDirectly: true])
        _ = panel // build it now, so the first opening is as fast as the rest
        // The preview panel is built the first time it's used: most people
        // rarely open it, and it would cost memory for nothing.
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
        hidePreview()
        guard panel.isVisible else { return }
        panel.orderOut(nil)
    }

    private func togglePreview() {
        if model.isPreviewing { hidePreview(); return }
        guard let screen = panel.screen else { return }
        model.isPreviewing = true
        previewPanel.setFrame(PanelPlacement.previewFrame(
            beside: panel.frame, size: PreviewView.size, visibleFrame: screen.visibleFrame
        ), display: false)
        previewPanel.orderFrontRegardless()
    }

    private func hidePreview() {
        model.isPreviewing = false
        previewPanel.orderOut(nil)
    }

    private func choose(_ item: ClipItem, plainText: Bool = false) {
        hide()
        guard let content = history.content(of: item) else { return }
        watcher.write(content, plainText: plainText)
        guard UserDefaults.standard.bool(forKey: Preference.pasteDirectly) else { return }
        // Without Accessibility permission this asks for it instead; the item
        // is on the clipboard either way, so Cmd+V still works.
        paster.paste()
    }

    private func delete(_ item: ClipItem) {
        history.delete(item)
        model.keepInRange(count: visibleItems.count)
    }

    /// The items shown: all of them, or the ones matching the search.
    private var visibleItems: [ClipItem] {
        SearchMatch.filter(history.items, query: model.query)
    }

    private var selectedItem: ClipItem? {
        let items = visibleItems
        return model.selection.flatMap { items.indices.contains($0) ? items[$0] : nil }
    }

    private func handle(_ key: HistoryPanel.Key) {
        let count = visibleItems.count
        switch key {
        case .up: model.move(by: -1, count: count)
        case .down: model.move(by: 1, count: count)
        case .dismiss: if model.escape() == .close { hide() }
        case .choose: selectedItem.map { choose($0) }
        case .choosePlain: selectedItem.map { choose($0, plainText: true) }
        case .delete: selectedItem.map(delete)
        case .togglePin: selectedItem.map(history.togglePin)
        case .preview: togglePreview()
        case .quick(let index):
            let items = visibleItems
            if items.indices.contains(index) { choose(items[index]) }
        }
    }

    private func makePanel() -> HistoryPanel {
        let view = HistoryPanelView(
            history: history,
            model: model,
            actions: .init(
                choose: { [weak self] in self?.choose($0) },
                togglePin: { [weak self] in self?.history.togglePin($0) },
                delete: { [weak self] in self?.delete($0) },
                preview: { [weak self] _ in self?.togglePreview() }
            )
        )
        let hosting = NSHostingView(rootView: view)
        hosting.frame.size = HistoryPanelView.size
        let panel = HistoryPanel(contentView: hosting)
        panel.onKey = { [weak self] in self?.handle($0) }
        panel.onResignKey = { [weak self] in self?.hide() }
        return panel
    }

    private func makePreviewPanel() -> PreviewPanel {
        let hosting = NSHostingView(rootView: PreviewView(history: history, model: model))
        hosting.frame.size = PreviewView.size
        return PreviewPanel(contentView: hosting)
    }
}
