import AppKit
import Observation

/// Apps whose copies are never recorded, such as password managers.
@MainActor
@Observable
final class ExcludedApps {
    static let storageKey = "excludedApps"

    /// Password managers offered as one-click suggestions, if installed.
    static let passwordManagers = [
        "com.apple.Passwords",
        "com.apple.keychainaccess",
        "com.1password.1password",
        "com.agilebits.onepassword7",
        "com.bitwarden.desktop",
        "org.keepassxc.keepassxc",
        "com.lastpass.LastPass",
        "com.dashlane.dashlanephonefinal",
        "com.nordsec.nordpass",
        "com.proton.pass.mac",
    ]

    /// Bundle IDs, in the order they were added.
    private(set) var ids: [String]

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.ids = defaults.stringArray(forKey: Self.storageKey) ?? []
    }

    func contains(_ bundleID: String?) -> Bool {
        bundleID.map(ids.contains) ?? false
    }

    func add(_ bundleID: String) {
        guard !ids.contains(bundleID) else { return }
        ids.append(bundleID)
        save()
    }

    func remove(_ bundleID: String) {
        ids.removeAll { $0 == bundleID }
        save()
    }

    func suggestions(
        isInstalled: (String) -> Bool = { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }
    ) -> [String] {
        Self.passwordManagers.filter { !ids.contains($0) && isInstalled($0) }
    }

    private func save() {
        defaults.set(ids, forKey: Self.storageKey)
    }
}
