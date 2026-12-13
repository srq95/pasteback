import SwiftUI

struct HistoryPanelView: View {
    nonisolated static let size = CGSize(width: 390, height: 500)

    struct Actions {
        var choose: (ClipItem) -> Void
        var togglePin: (ClipItem) -> Void
        var delete: (ClipItem) -> Void
        var preview: (ClipItem) -> Void
    }

    let history: HistoryStore
    @Bindable var model: HistoryPanelModel
    let actions: Actions
    @FocusState private var searchFocused: Bool

    @AppStorage(Appearance.storageKey) private var appearance = Appearance.default
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    var body: some View {
        let items = SearchMatch.filter(history.items, query: model.query)
        let arrow = model.layout.arrow
        let shape = PanelShape(arrow: arrow)
        VStack(spacing: 0) {
            header
            if history.items.isEmpty {
                emptyState
            } else if items.isEmpty {
                noMatches
            } else {
                list(items)
            }
            footer
        }
        .padding(arrow?.edge == .bottom ? .bottom : .top, arrow == nil ? 0 : PanelArrow.height)
        .frame(width: Self.size.width, height: model.layout.height)
        .panelSurface(appearance, arrow: arrow)
        .clipShape(shape)
        // Glass lights the top edge only. Without an outline, an arrow at the
        // bottom disappears over a dark window.
        .overlay(shape.strokeBorder(.primary.opacity(arrow == nil ? 0 : 0.22), lineWidth: 1).allowsHitTesting(false))
        // Opening: a quick settle, not a slow fade.
        .scaleEffect(isShown || reduceMotion ? 1 : 0.97, anchor: arrow.map { UnitPoint(x: $0.x / Self.size.width, y: $0.edge == .top ? 0 : 1) } ?? .topLeading)
        .opacity(isShown || reduceMotion ? 1 : 0)
        .onAppear {
            searchFocused = true
            withAnimation(.spring(duration: 0.16, bounce: 0.15)) { isShown = true }
        }
        .ignoresSafeArea()
        // A new identity on every opening resets scroll position and hover state.
        .id(model.openCount)
    }

    // MARK: - Parts

    /// The search field, always ready: just start typing.
    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("Search clipboard", text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .focused($searchFocused)
            if !model.query.isEmpty {
                Button {
                    model.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Clear search (esc)")
            } else if !history.items.isEmpty {
                Text(history.items.count == 1 ? "1 item" : "\(history.items.count) items")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 15)
        .padding(.bottom, 11)
    }

    private var noMatches: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(.tertiary)
            Text("No matches for “\(model.query)”")
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
            Text("Search looks at text, file names and the app it came from.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(nsImage: MenuBarIcon.image(paused: false))
                .resizable()
                .frame(width: 40, height: 38)
                .foregroundStyle(.tertiary)
            Text("Nothing copied yet")
                .font(.system(size: 13, weight: .semibold))
            Text("Copy text, images or files in any app and they show up here.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func list(_ items: [ClipItem]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    // Rows are identified by their item. With the position as
                    // identity, deleting one left its row on screen and
                    // removed the last row instead.
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        HistoryRow(
                            item: item,
                            history: history,
                            age: Self.age(of: item, at: model.openedAt),
                            position: index,
                            isSelected: item.id == model.selection,
                            actions: actions
                        )
                        .padding(.vertical, 2) // the gap belongs to a row, so hover doesn't flicker
                        .contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case .active: model.hover(item.id, mouse: NSEvent.mouseLocation)
                            case .ended: model.hoverEnded(item.id, mouse: NSEvent.mouseLocation)
                            }
                        }
                        .onTapGesture { actions.choose(item) }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
            }
            .scrollIndicators(.never)
            .onChange(of: model.scrollTarget) { _, target in
                if let target { proxy.scrollTo(target) }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            // Just the essentials; the rest are in Settings > Shortcuts and in
            // the tooltips of the row buttons.
            KeyHint(keys: "↩", label: "Paste")
            KeyHint(keys: "⇧↩", label: "Paste as plain text")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .overlay(alignment: .top) {
            Rectangle().fill(.separator.opacity(0.5)).frame(height: 0.5)
        }
    }
}

// MARK: - Timestamps

extension HistoryPanelView {
    static let ageFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }()

    /// "5 min ago", fixed at the moment the panel opened.
    static func age(of item: ClipItem, at openedAt: Date) -> String {
        if openedAt.timeIntervalSince(item.copiedAt) < 60 { return "Just now" }
        return ageFormatter.localizedString(for: item.copiedAt, relativeTo: openedAt)
    }
}

// MARK: - Row

private struct HistoryRow: View {
    let item: ClipItem
    let history: HistoryStore
    let age: String
    let position: Int
    let isSelected: Bool
    let actions: HistoryPanelView.Actions

    var body: some View {
        let source = SourceApps.info(for: item.sourceAppID)

        HStack(alignment: .top, spacing: 11) {
            leadingIcon(appIcon: source?.icon)

            VStack(alignment: .leading, spacing: 4) {
                content
                Text(([detail] + [source?.name, age]).compactMap(\.self).joined(separator: " · "))
                    .font(.system(size: 11))
                    .foregroundStyle(secondaryStyle)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trailing
        }
        .padding(.leading, 10)
        .padding(.trailing, 8)
        .padding(.vertical, 9)
        .background {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.045)))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
        .accessibilityAction(named: item.isPinned ? "Unpin" : "Pin") { actions.togglePin(item) }
        .accessibilityAction(named: "Delete") { actions.delete(item) }
    }

    // MARK: Content by kind

    @ViewBuilder
    private var content: some View {
        switch item.kind {
        case .text:
            let kind = ClipKind(item.text)
            Text(item.text.trimmingCharacters(in: .whitespacesAndNewlines))
                .font(.system(size: 13))
                .lineLimit(kind == .link ? 1 : 2)
                .truncationMode(kind == .link ? .middle : .tail)
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : (kind == .link ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary)))
        case .image:
            if let url = history.thumbnailURL(of: item), let preview = Thumbnails.preview(at: url) {
                // The full width of the row at a fixed height, cropped to fill;
                // ⌘Y shows the whole image.
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 96)
                    .overlay {
                        Image(nsImage: preview)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fill)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.primary.opacity(0.12), lineWidth: 0.5))
            } else {
                Text("Image").font(.system(size: 13))
            }
        case .files:
            let urls = item.fileURLs
            Text(urls.count == 1 ? urls[0].lastPathComponent : "\(urls[0].lastPathComponent) and \(urls.count - 1) more")
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        }
    }

    /// The first part of the line under the content.
    private var detail: String? {
        switch item.kind {
        case .text: nil
        case .image: item.imageWidth > 0 ? "\(item.imageWidth) × \(item.imageHeight)" : "Image"
        case .files:
            (item.fileURLs.first?.deletingLastPathComponent().path as NSString?)?.abbreviatingWithTildeInPath
        }
    }

    @ViewBuilder
    private func leadingIcon(appIcon: NSImage?) -> some View {
        Group {
            if item.kind == .files, let first = item.fileURLs.first {
                Image(nsImage: Thumbnails.icon(forFile: first)).resizable().interpolation(.high)
            } else if let appIcon {
                Image(nsImage: appIcon).resizable().interpolation(.high)
            } else {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? AnyShapeStyle(.white.opacity(0.2)) : AnyShapeStyle(.primary.opacity(0.07)))
                    .overlay {
                        Image(systemName: symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                    }
            }
        }
        .frame(width: 28, height: 28)
        .padding(.top, 1)
        .accessibilityHidden(true)
    }

    private var symbol: String {
        switch item.kind {
        case .text: ClipKind(item.text).symbol
        case .image: "photo"
        case .files: "doc"
        }
    }

    // MARK: Trailing: actions on the highlighted row, otherwise pin and number

    @ViewBuilder
    private var trailing: some View {
        if isSelected {
            HStack(spacing: 2) {
                RowButton(
                    symbol: item.isPinned ? "pin.slash.fill" : "pin.fill",
                    help: item.isPinned ? "Unpin (⌘P)" : "Pin (⌘P)"
                ) { actions.togglePin(item) }
                RowButton(symbol: "eye", help: "Preview (⌘Y)") { actions.preview(item) }
                RowButton(symbol: "trash", help: "Delete (⌫)") { actions.delete(item) }
            }
            .transition(.opacity)
        } else {
            VStack(alignment: .trailing, spacing: 6) {
                if position < 9 {
                    Text("⌘\(position + 1)")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 3)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(.tertiary.opacity(0.6), lineWidth: 0.5))
                        .help("Press ⌘\(position + 1) to paste")
                }
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .rotationEffect(.degrees(40))
                }
            }
            .padding(.top, 2)
        }
    }

    private var secondaryStyle: AnyShapeStyle {
        isSelected ? AnyShapeStyle(.white.opacity(0.78)) : AnyShapeStyle(.secondary)
    }

    private var accessibilityText: String {
        let body: String = switch item.kind {
        case .text: item.text
        case .image: "Image"
        case .files: item.fileURLs.map(\.lastPathComponent).joined(separator: ", ")
        }
        return (item.isPinned ? "Pinned. " : "") + body
    }
}

/// A small icon button shown on the highlighted row.
private struct RowButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Circle().fill(.white.opacity(isHovered ? 0.28 : 0.14)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// A key cap with a label, for the footer.
struct KeyHint: View {
    let keys: String
    let label: String

    var body: some View {
        HStack(spacing: 5) {
            Text(keys)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .padding(.horizontal, 5)
                .frame(minWidth: 18, minHeight: 17)
                .background(RoundedRectangle(cornerRadius: 4.5, style: .continuous).fill(.primary.opacity(0.08)))
            if !label.isEmpty {
                Text(label)
                    .font(.system(size: 11))
            }
        }
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}
