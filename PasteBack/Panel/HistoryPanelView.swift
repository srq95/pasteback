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
                LazyVStack(spacing: 4) {
                    ForEach(Array(history.items.enumerated()), id: \.element.id) { index, item in
                        HistoryRow(item: item, isSelected: index == model.selection)
                            .id(index)
                            .onContinuousHover { phase in
                                if case .active = phase {
                                    model.hover(index: index, mouse: NSEvent.mouseLocation)
                                }
                            }
                            .onTapGesture { onChoose(item) }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
            .onChange(of: model.selection) { _, selection in
                proxy.scrollTo(selection)
            }
        }
    }
}

private struct HistoryRow: View {
    let item: ClipItem
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.text.trimmingCharacters(in: .whitespacesAndNewlines))
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(item.copiedAt, format: .relative(presentation: .named))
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
