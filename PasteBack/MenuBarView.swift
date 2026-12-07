import SwiftUI

/// The dropdown under PasteBack's menu bar icon.
struct MenuBarView: View {
    static let recentCount = 6

    let history: HistoryStore
    let onShowPanel: () -> Void
    let onCopy: (ClipItem) -> Void

    @AppStorage(Appearance.storageKey) private var appearance = Appearance.default
    @Environment(\.openSettings) private var openSettings
    @Environment(\.dismiss) private var dismiss
    @State private var hovered: ClipItem.ID?
    @State private var copied: ClipItem.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            openPanelButton
                .padding(.horizontal, 12)
                .padding(.bottom, 12)

            if history.items.isEmpty {
                Text("Things you copy will appear here.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
            } else {
                sectionTitle("Recent")
                recent
            }

            Divider().padding(.horizontal, 12).padding(.top, 6)
            footer
        }
        .frame(width: 320)
    }

    private var header: some View {
        HStack(spacing: 9) {
            Image(systemName: "list.clipboard.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.accentColor)
            Text("PasteBack")
                .font(.system(size: 14, weight: .semibold))
            Spacer()
            Button {
                dismiss()
                NSApplication.shared.activate()
                openSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("Settings")
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var openPanelButton: some View {
        let button = Button {
            dismiss()
            onShowPanel()
        } label: {
            HStack {
                Text("Open Clipboard History")
                Spacer()
                Text("⌃⌘V").font(.system(size: 12, weight: .medium, design: .rounded)).opacity(0.75)
            }
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 4)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity)
        }
        .controlSize(.large)

        if #available(macOS 26, *), appearance.effective() == .liquidGlass {
            button.buttonStyle(.glassProminent)
        } else {
            button.buttonStyle(.borderedProminent)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.bottom, 4)
    }

    private var recent: some View {
        VStack(spacing: 2) {
            ForEach(history.items.prefix(Self.recentCount)) { item in
                Button {
                    onCopy(item)
                    withAnimation(.easeOut(duration: 0.15)) { copied = item.id }
                    Task {
                        try? await Task.sleep(for: .seconds(1.2))
                        withAnimation(.easeOut(duration: 0.2)) { if copied == item.id { copied = nil } }
                    }
                } label: {
                    recentRow(item)
                }
                .buttonStyle(.plain)
                .onHover { hovered = $0 ? item.id : (hovered == item.id ? nil : hovered) }
                .help("Copy")
            }
        }
        .padding(.horizontal, 8)
    }

    private func recentRow(_ item: ClipItem) -> some View {
        let source = SourceApps.info(for: item.sourceAppID)
        let isHovered = hovered == item.id
        return HStack(spacing: 9) {
            Group {
                if let icon = source?.icon {
                    Image(nsImage: icon).resizable().interpolation(.high)
                } else {
                    Image(systemName: ClipKind(item.text).symbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 18, height: 18)

            Text(item.text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\n", with: " "))
                .font(.system(size: 13))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            if copied == item.id {
                Label("Copied", systemImage: "checkmark")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.green)
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityLabel("Copied")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovered ? AnyShapeStyle(.primary.opacity(0.08)) : AnyShapeStyle(.clear))
        )
        .contentShape(Rectangle())
    }

    private var footer: some View {
        HStack {
            Button("Clear History", role: .destructive) { history.clear() }
                .disabled(history.items.isEmpty)
            Spacer()
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .buttonStyle(.borderless)
        .font(.system(size: 12))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}
