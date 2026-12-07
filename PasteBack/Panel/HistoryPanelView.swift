import SwiftUI

struct HistoryPanelView: View {
    static let size = CGSize(width: 380, height: 480)
    private static let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)

    let history: HistoryStore
    let model: PanelModel
    let onChoose: (ClipItem) -> Void

    @AppStorage(Appearance.storageKey) private var appearance = Appearance.default
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    var body: some View {
        VStack(spacing: 0) {
            header
            if history.items.isEmpty {
                emptyState
            } else {
                list
            }
            footer
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .surface(appearance, in: Self.shape)
        .clipShape(Self.shape)
        // Opening: a quick settle, not a slow fade.
        .scaleEffect(isShown || reduceMotion ? 1 : 0.97, anchor: .topLeading)
        .opacity(isShown || reduceMotion ? 1 : 0)
        .onAppear {
            withAnimation(.spring(duration: 0.16, bounce: 0.15)) { isShown = true }
        }
        .ignoresSafeArea()
        // A new identity on every opening resets scroll position and hover state.
        .id(model.openCount)
    }

    // MARK: - Parts

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Clipboard")
                .font(.system(size: 15, weight: .semibold))
            Spacer()
            if !history.items.isEmpty {
                Text(history.items.count == 1 ? "1 item" : "\(history.items.count) items")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 10)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "list.clipboard")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.tertiary)
            Text("Nothing copied yet")
                .font(.system(size: 13, weight: .semibold))
            Text("Copy text in any app and it shows up here.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(history.items.enumerated()), id: \.element.id) { index, item in
                        HistoryRow(
                            item: item,
                            age: Self.age(of: item, at: model.openedAt),
                            isSelected: index == model.selection
                        )
                        .padding(.vertical, 2) // the gap belongs to a row, so hover doesn't flicker
                        .contentShape(Rectangle())
                        .id(index)
                        .onContinuousHover { phase in
                            switch phase {
                            case .active: model.hover(index: index, mouse: NSEvent.mouseLocation)
                            case .ended: model.hoverEnded(index: index, mouse: NSEvent.mouseLocation)
                            }
                        }
                        .onTapGesture { onChoose(item) }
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
        HStack(spacing: 14) {
            KeyHint(keys: "↑↓", label: "Select")
            KeyHint(keys: "↩", label: "Paste")
            Spacer()
            KeyHint(keys: "esc", label: "Close")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .overlay(alignment: .top) {
            Rectangle().fill(.separator.opacity(0.5)).frame(height: 0.5)
        }
    }
}

// MARK: - Timestamps

private extension HistoryPanelView {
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

struct HistoryRow: View {
    let item: ClipItem
    let age: String
    let isSelected: Bool
    var lineLimit = 2

    var body: some View {
        let kind = ClipKind(item.text)
        let source = SourceApps.info(for: item.sourceAppID)

        HStack(alignment: .top, spacing: 11) {
            RowIcon(kind: kind, appIcon: source?.icon, isSelected: isSelected)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.text.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.system(size: 13))
                    .lineLimit(kind == .link ? 1 : lineLimit)
                    .truncationMode(kind == .link ? .middle : .tail)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white) : textStyle(kind))
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text([source?.name, age].compactMap(\.self).joined(separator: " · "))
                    .font(.system(size: 11))
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white.opacity(0.75)) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.045)))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }

    private func textStyle(_ kind: ClipKind) -> AnyShapeStyle {
        kind == .link ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary)
    }
}

/// The app the copy came from, with a small badge for links; a symbol if the
/// app isn't known.
private struct RowIcon: View {
    let kind: ClipKind
    let appIcon: NSImage?
    let isSelected: Bool

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if let appIcon {
                Image(nsImage: appIcon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 28, height: 28)
            } else {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? AnyShapeStyle(.white.opacity(0.2)) : AnyShapeStyle(.primary.opacity(0.07)))
                    .frame(width: 28, height: 28)
                    .overlay {
                        Image(systemName: kind.symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                    }
            }
            if appIcon != nil, kind == .link {
                Image(systemName: "link")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 13, height: 13)
                    .background(Circle().fill(Color.accentColor))
                    .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1))
                    .offset(x: 3, y: 3)
            }
        }
        .frame(width: 28, height: 28)
        .padding(.top, 1)
        .accessibilityHidden(true)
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
            Text(label)
                .font(.system(size: 11))
        }
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}
