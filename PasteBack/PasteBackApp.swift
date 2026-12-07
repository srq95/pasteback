import SwiftUI

@main
struct PasteBackApp: App {
    @State private var watcher = ClipboardWatcher(autoStart: true)

    var body: some Scene {
        MenuBarExtra("PasteBack", systemImage: "list.clipboard") {
            if let text = watcher.latestText {
                Text("Last copied: \(text.menuPreview)")
            } else {
                Text("Nothing copied yet")
            }
            Text("Copies seen: \(watcher.capturedCount)")

            Divider()

            Button("Quit PasteBack") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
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
