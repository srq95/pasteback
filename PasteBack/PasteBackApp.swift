import OSLog
import SwiftData
import SwiftUI

@main
struct PasteBackApp: App {
    @State private var history: HistoryStore
    private let watcher: ClipboardWatcher
    private let panel: PanelController

    init() {
        let history = HistoryStore(container: Self.makeContainer())
        let watcher = ClipboardWatcher { history.add($0) }
        watcher.start()
        _history = State(initialValue: history)
        self.watcher = watcher
        self.panel = PanelController(history: history, watcher: watcher)
    }

    var body: some Scene {
        MenuBarExtra("PasteBack", systemImage: "list.clipboard") {
            Button("Show Clipboard History") { panel.show() }
                .keyboardShortcut("v", modifiers: [.command, .control])
            Divider()

            if history.items.isEmpty {
                Text("Nothing copied yet")
            } else {
                ForEach(history.items) { item in
                    Button(item.text.menuPreview) { watcher.write(item.text) }
                }
                Divider()
                Button("Clear History") { history.clear() }
            }

            Divider()

            Button("Quit PasteBack") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }

    /// Falls back to an in-memory history if the saved one can't be opened,
    /// so the app still works (it just forgets on quit).
    private static func makeContainer() -> ModelContainer {
        do {
            return try HistoryStore.makeContainer()
        } catch {
            Logger(subsystem: "io.github.srq95.pasteback", category: "history")
                .error("Couldn't open saved history, using a temporary one: \(error.localizedDescription)")
            // An in-memory container only fails if the model itself is broken.
            return try! HistoryStore.makeContainer(inMemory: true)
        }
    }
}

private extension String {
    /// First line, shortened, so long copies don't stretch the menu.
    var menuPreview: String {
        let firstLine = split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        return firstLine.count > 40 ? firstLine.prefix(40) + "…" : firstLine
    }
}
