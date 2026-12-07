import SwiftUI

struct HistoryPanelView: View {
    static let size = CGSize(width: 360, height: 440)

    let history: HistoryStore
    let model: PanelModel
    let onChoose: (ClipItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Clipboard")
                .font(.headline)
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 8)

            if history.items.isEmpty {
                ContentUnavailableView(
                    "Nothing copied yet",
                    systemImage: "list.clipboard",
                    description: Text("Things you copy will appear here.")
                )
            } else {
                list
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .ignoresSafeArea()
        // A new identity on every opening resets scroll position and hover state.
        .id(model.openCount)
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
                .padding(.horizontal, 8)
                .padding(.bottom, 6)
            }
            .onChange(of: model.scrollTarget) { _, target in
                if let target { proxy.scrollTo(target) }
            }
        }
    }
}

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

private struct HistoryRow: View {
    let item: ClipItem
    let age: String
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.text.trimmingCharacters(in: .whitespacesAndNewlines))
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(age)
                .font(.caption)
                .foregroundStyle(isSelected ? .white.opacity(0.8) : .secondary)
        }
        .padding(10)
        .foregroundStyle(isSelected ? .white : .primary)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary.opacity(0.5)))
        )
        .contentShape(Rectangle())
    }
}
