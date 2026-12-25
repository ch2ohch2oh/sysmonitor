import SwiftUI

/// Switches for the menu bar readings, reorderable by dragging their handles.
struct MenuBarReadingRows: View {
    @ObservedObject var preferences: MenuBarPreferences
    @State private var dragged: MenuBarMetric?
    @State private var startIndex = 0
    @State private var dragOffset: CGFloat = 0
    @GestureState private var isDragging = false

    private let rowHeight: CGFloat = 34
    private var order: [MenuBarMetric] { preferences.layout.order }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(order.enumerated()), id: \.element) { index, metric in
                row(metric, at: index)
            }
        }
        .coordinateSpace(name: "readings")
        .padding(.vertical, -6)
        // Also covers drags the system cancels, which never report an end.
        .onChange(of: isDragging) { active in
            if !active { withAnimation(.easeOut(duration: 0.12)) { dragged = nil; dragOffset = 0 } }
        }
    }

    private func row(_ metric: MenuBarMetric, at index: Int) -> some View {
        let isLifted = dragged == metric
        return HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal")
                .foregroundColor(.secondary)
                .frame(width: 18, height: 22)
                .contentShape(Rectangle())
                .focusable()
                .onMoveCommand { direction in
                    if direction == .up { move(metric, to: index - 1) }
                    if direction == .down { move(metric, to: index + 1) }
                }
                .gesture(reorderGesture(metric, at: index))
                .help("Drag to reorder, or select and press the up or down arrow key")
                .accessibilityHidden(true)
            Toggle(metric.title, isOn: Binding(
                get: { preferences.layout.shown.contains(metric) },
                set: { preferences.layout.setShown($0, for: metric) }
            ))
            .disabled(preferences.layout.isLocked(metric))
            .help(preferences.layout.isLocked(metric) ? "At least one reading stays in the menu bar" : "")
            .accessibilityAction(named: "Move Up") { move(metric, to: index - 1) }
            .accessibilityAction(named: "Move Down") { move(metric, to: index + 1) }
        }
        .frame(height: rowHeight)
        .background {
            if isLifted {
                RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor))
                    .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
                    .padding(.horizontal, -6)
            }
        }
        .overlay(alignment: .bottom) {
            if index < order.count - 1 && dragged == nil { Divider() }
        }
        .offset(y: isLifted ? dragOffset - CGFloat(index - startIndex) * rowHeight : 0)
        .zIndex(isLifted ? 1 : 0)
        .contextMenu {
            Button("Move Up") { move(metric, to: index - 1) }.disabled(index == 0)
            Button("Move Down") { move(metric, to: index + 1) }.disabled(index == order.count - 1)
        }
    }

    private func reorderGesture(_ metric: MenuBarMetric, at index: Int) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .named("readings"))
            .updating($isDragging) { _, active, _ in active = true }
            .onChanged { gesture in
                if dragged != metric { dragged = metric; startIndex = index }
                dragOffset = gesture.translation.height
                move(metric, to: startIndex + Int((dragOffset / rowHeight).rounded()))
            }
    }

    private func move(_ metric: MenuBarMetric, to index: Int) {
        withAnimation(.easeOut(duration: 0.12)) { preferences.layout.move(metric, to: index) }
    }
}
