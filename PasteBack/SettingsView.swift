import KeyboardShortcuts
import SwiftUI

struct SettingsView: View {
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.default

    var body: some View {
        Form {
            Section {
                Picker("Style", selection: $appearance) {
                    ForEach(Appearance.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .pickerStyle(.radioGroup)
                .disabled(!Appearance.isGlassAvailable)

                Text(styleDescription)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Appearance")
            }

            Section {
                KeyboardShortcuts.Recorder("Open clipboard history:", name: .showHistory)
            } header: {
                Text("Shortcut")
            } footer: {
                Text("Cmd+Shift+V works too, but then it no longer does “Paste and Match Style” in other apps.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize()
    }

    private var styleDescription: String {
        if !Appearance.isGlassAvailable {
            return "Liquid Glass needs macOS 26 or later, so PasteBack uses Classic."
        }
        return switch appearance {
        case .liquidGlass: "Translucent glass that picks up the colors behind it."
        case .classic: "Frosted and calmer, with clearer edges. Easier to read over busy backgrounds."
        }
    }
}
