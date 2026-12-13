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
    /// Free the panel's UI, caches and unused heap a while after last use.
    static let saveMemoryWhenIdle = "saveMemoryWhenIdle"
    /// Show the icon and dropdown in the menu bar.
    static let showInMenuBar = "showInMenuBar"
    /// Seconds before memory is freed (not in Settings; for testing).
    static let idleReleaseSeconds = "idleReleaseSeconds"

    static func registerDefaults(in defaults: UserDefaults = .standard) {
        defaults.register(defaults: [pasteDirectly: true, saveMemoryWhenIdle: true, showInMenuBar: true,
                                     PanelPosition.storageKey: PanelPosition.default.rawValue,
                                     PrivateCopy.storageKey: true])
    }
}

/// Shows and hides the history panel, and handles its keys.
@MainActor
final class PanelController {
    private let history: HistoryStore
    private let watcher: ClipboardWatcher
    private let paster = Paster()
    let model: HistoryPanelModel
    private let defaults: UserDefaults
    private let idleDelay: TimeInterval
    private let locateCaret: () -> CaretLocator.Found?

    // Built on first use and freed again when idle (see `scheduleIdleRelease`).
    private(set) var panelStorage: HistoryPanel?
    private var previewStorage: PreviewPanel?
    private var idleRelease: DispatchWorkItem?

    private var panel: HistoryPanel {
        if let panelStorage { return panelStorage }
        let panel = makePanel()
        panelStorage = panel
        return panel
    }

    private var previewPanel: PreviewPanel {
        if let previewStorage { return previewStorage }
        let preview = makePreviewPanel()
        previewStorage = preview
        return preview
    }

    var isPanelLoaded: Bool { panelStorage != nil }
    var isPanelVisible: Bool { panelStorage?.isVisible ?? false }

    init(
        history: HistoryStore,
        watcher: ClipboardWatcher,
        defaults: UserDefaults = .standard,
        idleDelay: TimeInterval? = nil,
        registersShortcut: Bool = true,
        locateCaret: @escaping () -> CaretLocator.Found? = {
            CaretLocator.locate(in: NSWorkspace.shared.frontmostApplication?.processIdentifier)
        }
    ) {
        self.locateCaret = locateCaret
        self.history = history
        self.model = HistoryPanelModel { query in SearchMatch.filter(history.items, query: query).map(\.id) }
        self.watcher = watcher
        self.defaults = defaults
        Preference.registerDefaults(in: defaults)
        let configured = defaults.double(forKey: Preference.idleReleaseSeconds)
        self.idleDelay = idleDelay ?? (configured > 0 ? configured : 300)
        _ = panel // build it now, so the first opening is as fast as the rest
        // The preview panel is built the first time it's used: most people
        // rarely open it, and it would cost memory for nothing.
        if registersShortcut {
            KeyboardShortcuts.onKeyDown(for: .showHistory) { [weak self] in
                self?.toggle()
            }
        }
        // Counts from launch too: if the panel isn't used, it's freed later.
        scheduleIdleRelease()
    }

    func toggle() {
        isPanelVisible ? hide() : show()
    }

    func show() {
        idleRelease?.cancel()
        let (frame, layout) = placement()
        model.reset(layout: layout)
        panel.setFrame(frame, display: true)
        panel.invalidateShadow() // the arrow changes the outline
        // Take keyboard focus without activating PasteBack, so the app you
        // were using stays frontmost.
        panel.orderFrontRegardless()
        panel.makeKey()
    }

    /// At the typing cursor if that's the setting and it can be found, else in
    /// the text field, else at the mouse.
    private func placement() -> (NSRect, PanelPlacement.Layout) {
        let position = defaults.string(forKey: PanelPosition.storageKey).flatMap(PanelPosition.init) ?? .default
        if position == .caret, let found = locateCaret(),
           let screen = NSScreen.screens.first(where: { $0.visibleFrame.contains(NSPoint(x: found.rect.minX, y: found.rect.midY)) }) {
            return PanelPlacement.beside(found.rect, showsArrow: found.kind == .caret, visibleFrame: screen.visibleFrame)
        }
        let size = HistoryPanelView.size
        let mouse = NSEvent.mouseLocation
        let visibleFrame = (NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main)?.visibleFrame ?? .zero
        let origin = position == .center
            ? PanelPlacement.centered(size: size, visibleFrame: visibleFrame)
            : PanelPlacement.origin(mouse: mouse, size: size, visibleFrame: visibleFrame)
        return (NSRect(origin: origin, size: size), .init())
    }

    func hide() {
        hidePreview()
        guard let panel = panelStorage, panel.isVisible else { return }
        panel.orderOut(nil)
        scheduleIdleRelease()
    }

    // MARK: Saving memory when idle

    /// A while after the panel closes, frees its UI, the preview and icon
    /// caches, and unused heap. Opening it again rebuilds it before it's
    /// shown, so it never appears half drawn.
    private func scheduleIdleRelease() {
        idleRelease?.cancel()
        guard defaults.bool(forKey: Preference.saveMemoryWhenIdle) else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.releaseIfIdle() }
        }
        idleRelease = work
        DispatchQueue.main.asyncAfter(deadline: .now() + idleDelay, execute: work)
    }

    func releaseIfIdle() {
        guard defaults.bool(forKey: Preference.saveMemoryWhenIdle), !isPanelVisible else { return }
        panelStorage?.close()
        panelStorage = nil
        previewStorage?.close()
        previewStorage = nil
        Thumbnails.purge()
        SourceApps.purge()
        MemoryRelief.returnUnusedMemory()
    }

    private func togglePreview() {
        if model.isPreviewing { hidePreview(); return }
        guard isPanelVisible else { return }
        guard let screen = panel.screen else { return }
        model.isPreviewing = true
        var body = panel.frame
        if model.layout.arrow?.edge == .top { body.size.height -= PanelArrow.height }
        previewPanel.setFrame(PanelPlacement.previewFrame(
            beside: body, size: PreviewView.size, visibleFrame: screen.visibleFrame
        ), display: false)
        previewPanel.orderFrontRegardless()
    }

    private func hidePreview() {
        model.isPreviewing = false
        previewStorage?.orderOut(nil)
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

    private func delete(_ item: ClipItem, usingKeyboard: Bool) {
        let content = history.content(of: item) // before an image's file is gone
        model.remove(item.id, usingKeyboard: usingKeyboard) { history.delete(item) }
        if let content { watcher.removeFromClipboard(content) }
    }

    /// The items shown: all of them, or the ones matching the search.
    private var visibleItems: [ClipItem] {
        SearchMatch.filter(history.items, query: model.query)
    }

    private var selectedItem: ClipItem? {
        visibleItems.first { $0.id == model.selection }
    }

    private func handle(_ key: HistoryPanel.Key) {
        switch key {
        case .up: model.move(by: -1)
        case .down: model.move(by: 1)
        case .dismiss: if model.escape() == .close { hide() }
        case .choose: selectedItem.map { choose($0) }
        case .choosePlain: selectedItem.map { choose($0, plainText: true) }
        case .delete: selectedItem.map { delete($0, usingKeyboard: true) }
        case .togglePin:
            guard let item = selectedItem else { return }
            history.togglePin(item)
            model.followSelection()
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
                delete: { [weak self] in self?.delete($0, usingKeyboard: false) },
                preview: { [weak self] _ in self?.togglePreview() }
            )
        )
        let hosting = NSHostingView(rootView: view)
        hosting.frame.size = HistoryPanelView.size
        let panel = HistoryPanel(contentView: hosting)
        panel.onKey = { [weak self] in self?.handle($0) }
        panel.isSearching = { [weak self] in self?.model.query.isEmpty == false }
        panel.onScroll = { [weak self] in self?.model.scrolled() }
        panel.onResignKey = { [weak self] in self?.hide() }
        return panel
    }

    private func makePreviewPanel() -> PreviewPanel {
        let hosting = NSHostingView(rootView: PreviewView(history: history, model: model))
        hosting.frame.size = PreviewView.size
        return PreviewPanel(contentView: hosting)
    }
}
