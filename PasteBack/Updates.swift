import AppKit
import Sparkle

/// Automatic updates, with Sparkle: the standard update library for Mac apps
/// outside the App Store.
///
/// PasteBack checks the update feed (published with each GitHub release)
/// once a day. Updates are only installed if they're signed with PasteBack's
/// update key, whose private half never leaves the developer's keychain.
@MainActor
final class Updates: NSObject, SPUUpdaterDelegate {
    nonisolated static let feedURL = "https://github.com/srq95/pasteback/releases/latest/download/appcast.xml"
    /// For testing a release before it's published: a local feed to use instead.
    nonisolated static let feedOverrideKey = "updateFeedURL"

    /// The one updater, for views with no direct reference to it.
    static var shared: Updates?

    private var controller: SPUStandardUpdaterController!

    override init() {
        super.init()
        // Not while tests run: they launch the app and shouldn't check online.
        let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        controller = SPUStandardUpdaterController(startingUpdater: !isTesting, updaterDelegate: self, userDriverDelegate: nil)
    }

    var updater: SPUUpdater { controller.updater }

    /// Checks now and shows the result (a new version, or "You're up to date").
    func checkForUpdates() {
        NSApplication.shared.activate()
        controller.checkForUpdates(nil)
    }

    var checksAutomatically: Bool {
        get { updater.automaticallyChecksForUpdates }
        set { updater.automaticallyChecksForUpdates = newValue }
    }

    nonisolated func feedURLString(for updater: SPUUpdater) -> String? {
        UserDefaults.standard.string(forKey: Self.feedOverrideKey) ?? Self.feedURL
    }
}
