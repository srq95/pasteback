import SwiftUI

// The parts every Settings tab is built from. The rules:
//
// - A tab is a list of titled sections (`SettingsForm`, `Section("Title")`).
// - A section is made of `SettingRow`s: icon, title, an optional short
//   explanation, and one control on the right, vertically centered.
// - On or off is a switch (`SettingToggle`). One of several is a pop-up menu
//   (`SettingPicker`). An action is a plain button. A fact is `SettingStatus`.
// - Icons share one style; red is only for erasing.
// - Explanations go under the title, never in section footers.

struct SettingsForm<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Form { content }
            .formStyle(.grouped)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct SettingRow<Icon: View, Control: View>: View {
    let title: String
    let detail: String?
    let icon: Icon
    let control: Control

    init(_ title: String, detail: String? = nil, @ViewBuilder icon: () -> Icon, @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.icon = icon()
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 12) {
            icon
                .frame(width: 26, height: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail {
                    Text(detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            control
                .fixedSize()
        }
        .frame(minHeight: 30)
    }
}

extension SettingRow where Icon == SettingIcon {
    init(
        _ title: String, detail: String? = nil, symbol: String, isDestructive: Bool = false,
        @ViewBuilder control: () -> Control
    ) {
        self.init(title, detail: detail, icon: { SettingIcon(symbol: symbol, isDestructive: isDestructive) }, control: control)
    }
}

struct SettingIcon: View {
    let symbol: String
    var isDestructive = false

    var body: some View {
        let color = isDestructive ? Color.red : .accentColor
        RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(color.opacity(0.15))
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(color)
            }
    }
}

struct SettingToggle: View {
    let title: String
    let detail: String?
    let symbol: String
    @Binding var isOn: Bool

    init(_ title: String, detail: String? = nil, symbol: String, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        self.symbol = symbol
        self._isOn = isOn
    }

    var body: some View {
        SettingRow(title, detail: detail, symbol: symbol) {
            Toggle(title, isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }
}

struct SettingPicker<Value: Hashable, Options: View>: View {
    let title: String
    let detail: String?
    let symbol: String
    @Binding var selection: Value
    let options: Options

    init(
        _ title: String, detail: String? = nil, symbol: String, selection: Binding<Value>,
        @ViewBuilder options: () -> Options
    ) {
        self.title = title
        self.detail = detail
        self.symbol = symbol
        self._selection = selection
        self.options = options()
    }

    var body: some View {
        SettingRow(title, detail: detail, symbol: symbol) {
            Picker(title, selection: $selection) { options }
                .pickerStyle(.menu)
                .labelsHidden()
        }
    }
}

/// Something that's true and can't be changed here.
struct SettingStatus: View {
    let text: String
    var isGood = true

    init(_ text: String, isGood: Bool = true) {
        self.text = text
        self.isGood = isGood
    }

    var body: some View {
        HStack(spacing: 5) {
            if isGood { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
            Text(text).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
