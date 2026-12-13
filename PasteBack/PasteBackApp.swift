import OSLog
import SwiftData
import SwiftUI

@main
struct PasteBackApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage(Preference.showInMenuBar) private var showInMenuBar = true
    @State private var history: HistoryStore
    private let watcher: ClipboardWatcher
    private let excluded: ExcludedApps
    private let forgetting: ForgetScheduler
    private let panel: PanelController
    private let settings: SettingsWindowController
    private let updates: Updates

    init() {
        // A menu bar app has no windows most of the time, which makes macOS
        // consider quitting it to save memory ("automatic termination").
        // PasteBack must keep running to save your copies.
        ProcessInfo.processInfo.disableAutomaticTermination("PasteBack watches the clipboard")
        Preference.registerDefaults()
        let updates = Updates()
        Updates.shared = updates
        self.updates = updates
        UserDefaults.standard.register(defaults: [
            HistoryStore.limitKey: HistoryStore.defaultLimit,
            ForgetWhen.storageKey: ForgetWhen.default.rawValue,
            MaxAge.storageKey: MaxAge.default.rawValue,
        ])
        let history = HistoryStore(
            container: Self.makeContainer(),
            limit: UserDefaults.standard.integer(forKey: HistoryStore.limitKey)
        )
        let excluded = ExcludedApps()
        let watcher = ClipboardWatcher(
            isExcluded: { excluded.contains($0) },
            skipsPrivateBrowsing: { UserDefaults.standard.bool(forKey: PrivateCopy.storageKey) }
        ) {
            history.add($0.content, sourceAppID: $0.sourceAppID)
        }
        watcher.start()
        let forgetting = ForgetScheduler(history: history)
        forgetting.start()
        _history = State(initialValue: history)
        self.forgetting = forgetting
        self.excluded = excluded
        self.watcher = watcher
        self.panel = PanelController(history: history, watcher: watcher)
        let settings = SettingsWindowController {
            SettingsView(history: history, excluded: excluded, forgetting: forgetting)
        }
        SettingsWindowController.shared = settings
        self.settings = settings
    }

    var body: some Scene {
        MenuBarExtra(isInserted: $showInMenuBar) {
            MenuBarView(
                history: history,
                watcher: watcher,
                onShowPanel: { panel.show() },
                onCopy: { item in history.content(of: item).map { watcher.write($0) } },
                onOpenSettings: { settings.show() },
                onCheckForUpdates: { updates.checkForUpdates() }
            )
        }
        label: {
            MenuBarLabel(watcher: watcher)
        }
        .menuBarExtraStyle(.window)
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

/// The menu bar icon; shows a pause sign while recording is paused.
private struct MenuBarLabel: View {
    let watcher: ClipboardWatcher

    var body: some View {
        Image(nsImage: MenuBarIcon.image(paused: watcher.isPaused))
    }
}
