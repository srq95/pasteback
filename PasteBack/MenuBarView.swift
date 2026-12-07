import KeyboardShortcuts
import SwiftUI

/// The dropdown under PasteBack's menu bar icon.
struct MenuBarView: View {
    static let recentCount = 6

    let history: HistoryStore
    let watcher: ClipboardWatcher
    let onShowPanel: () -> Void
    let onCopy: (ClipItem) -> Void
    var onOpenSettings: () -> Void = {}
    var onCheckForUpdates: () -> Void = {}

    @AppStorage(Appearance.storageKey) private var appearance = Appearance.default
    @Environment(\.dismiss) private var dismiss
    @State private var copied: ClipItem.ID?
    @State private var openedAt = Date.now

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            openPanelButton
                .padding(.horizontal, 14)
                .padding(.bottom, 14)

            if history.items.isEmpty {
                emptyState
            } else {
                let pinned = history.items.filter(\.isPinned).prefix(3)
                let recent = history.items.filter { !$0.isPinned }.prefix(Self.recentCount)
                if !pinned.isEmpty { section("Pinned", items: Array(pinned)) }
                if !recent.isEmpty { section("Recent", items: Array(recent)) }
            }

            footer
        }
        .frame(width: 340)
        .fixedSize(horizontal: false, vertical: true)
        // The dropdown's window doesn't follow its content on its own: after
        // Clear, or with only a few items, it would keep its old height and
        // leave an empty, shadowed area. Fit it whenever the content changes.
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            contentHeight = height
            fitWindow()
        }
        .background(WindowAccessor { found in
            windowRef.window = found
            fitWindow()
        })
        .onAppear { openedAt = .now }
    }

    @State private var windowRef = WeakWindow()
    private var window: NSWindow? { windowRef.window }
    @State private var contentHeight: CGFloat = 0

    private func fitWindow() {
        guard let window, contentHeight > 0 else { return }
        WindowFit.fit(window, contentHeight: contentHeight)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 11) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text("PasteBack")
                    .font(.system(size: 14, weight: .semibold))
                HStack(spacing: 5) {
                    Circle()
                        .fill(watcher.isPaused ? Color.orange : Color.green)
                        .frame(width: 6, height: 6)
                    Text(statusText)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

            Spacer()

            Toggle(isOn: Binding(get: { !watcher.isPaused }, set: { watcher.isPaused = !$0 })) {
                Text("Save new copies")
            }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .labelsHidden()
            .help(watcher.isPaused ? "Resume saving copies" : "Pause: new copies won't be saved")
        }
        .padding(.horizontal, 16)
        .padding(.top, 15)
        .padding(.bottom, 14)
    }

    private var statusText: String {
        if watcher.isPaused { return "Paused · new copies aren't saved" }
        let count = history.items.count
        return count == 1 ? "1 item" : "\(count) items"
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
                if let shortcut = KeyboardShortcuts.getShortcut(for: .showHistory) {
                    Text(shortcut.description)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .opacity(0.8)
                }
            }
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
        }
        .controlSize(.large)

        if #available(macOS 26, *), appearance.effective() == .liquidGlass {
            button.buttonStyle(.glassProminent)
        } else {
            button.buttonStyle(.borderedProminent)
        }
    }

    // MARK: Lists

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(nsImage: MenuBarIcon.image(paused: false))
                .resizable()
                .frame(width: 30, height: 28)
                .foregroundStyle(.tertiary)
            Text("Things you copy will appear here.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }

    private func section(_ title: String, items: [ClipItem]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 18)
                .padding(.bottom, 3)
            ForEach(items) { item in
                MenuRow(item: item, history: history, age: HistoryPanelView.age(of: item, at: openedAt), isCopied: copied == item.id) {
                    onCopy(item)
                    withAnimation(.easeOut(duration: 0.15)) { copied = item.id }
                    Task {
                        try? await Task.sleep(for: .seconds(1.2))
                        withAnimation(.easeOut(duration: 0.2)) { if copied == item.id { copied = nil } }
                    }
                }
            }
            .padding(.horizontal, 8)
        }
        .padding(.bottom, 10)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 8) {
            FooterButton(title: "Settings", symbol: "gearshape") {
                dismiss()
                onOpenSettings()
            }
            FooterButton(title: "Clear", symbol: "trash", isDisabled: !history.items.contains { !$0.isPinned }) {
                history.clear()
            }
            .help("Clear History (keeps pinned items)")
            FooterButton(title: "Updates", symbol: "arrow.down.circle") {
                dismiss()
                onCheckForUpdates()
            }
            .help("Check for Updates…")
            FooterButton(title: "Quit", symbol: "power") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .overlay(alignment: .top) {
            Rectangle().fill(.separator.opacity(0.6)).frame(height: 0.5).padding(.horizontal, 14)
        }
    }
}

/// One copy in the dropdown. Clicking it copies it (and shows a check).
private struct MenuRow: View {
    let item: ClipItem
    let history: HistoryStore
    let age: String
    let isCopied: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                icon
                    .frame(width: 20, height: 20)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous)) // keep image thumbnails inside

                Group {
                    switch item.kind {
                    case .text:
                        Text(item.text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\n", with: " "))
                    case .image:
                        Text(item.imageWidth > 0 ? "Image · \(item.imageWidth) × \(item.imageHeight)" : "Image")
                    case .files:
                        Text(item.fileURLs.map(\.lastPathComponent).joined(separator: ", "))
                    }
                }
                .font(.system(size: 13))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

                if isCopied {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.green)
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityLabel("Copied")
                } else {
                    Text(age)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isHovered ? AnyShapeStyle(.primary.opacity(0.08)) : AnyShapeStyle(.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("Copy to clipboard")
    }

    @ViewBuilder
    private var icon: some View {
        if item.kind == .image, let url = history.thumbnailURL(of: item), let preview = Thumbnails.preview(at: url) {
            Image(nsImage: preview)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        } else if item.kind == .files, let first = item.fileURLs.first {
            Image(nsImage: Thumbnails.icon(forFile: first)).resizable()
        } else if let appIcon = SourceApps.info(for: item.sourceAppID)?.icon {
            Image(nsImage: appIcon).resizable().interpolation(.high)
        } else {
            Image(systemName: ClipKind(item.text).symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
        }
    }
}

/// An icon-over-label button in the dropdown's footer.
private struct FooterButton: View {
    let title: String
    let symbol: String
    var isDisabled = false
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .medium))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(isDisabled ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isHovered && !isDisabled ? AnyShapeStyle(.primary.opacity(0.08)) : AnyShapeStyle(.primary.opacity(0.03)))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { isHovered = $0 }
    }
}
