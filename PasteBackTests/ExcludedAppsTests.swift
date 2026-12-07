import Foundation
import Testing
@testable import PasteBack

@MainActor
struct ExcludedAppsTests {
    let defaults: UserDefaults
    let apps: ExcludedApps

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "PasteBackTests-\(UUID().uuidString)"))
        apps = ExcludedApps(defaults: defaults)
    }

    @Test func startsEmpty() {
        #expect(apps.ids.isEmpty)
        #expect(!apps.contains("com.example.App"))
    }

    @Test func addAndRemove() {
        apps.add("com.example.App")
        #expect(apps.contains("com.example.App"))

        apps.remove("com.example.App")
        #expect(!apps.contains("com.example.App"))
    }

    @Test func addingTwiceKeepsOneEntry() {
        apps.add("com.example.App")
        apps.add("com.example.App")

        #expect(apps.ids == ["com.example.App"])
    }

    @Test func isRememberedAcrossLaunches() {
        apps.add("com.example.App")

        #expect(ExcludedApps(defaults: defaults).contains("com.example.App"))
    }

    @Test func unknownSourceIsNeverExcluded() {
        apps.add("com.example.App")

        #expect(!apps.contains(nil))
    }

    /// Only password managers that are actually installed are suggested,
    /// and not ones already excluded.
    @Test func suggestsInstalledPasswordManagersNotYetExcluded() {
        let installed: Set<String> = ["com.1password.1password", "com.bitwarden.desktop"]
        apps.add("com.bitwarden.desktop")

        let suggestions = apps.suggestions(isInstalled: { installed.contains($0) })

        #expect(suggestions == ["com.1password.1password"])
    }
}
