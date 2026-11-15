import SwiftUI
import SwiftData

/// The map: dot-grid canvas, links and concept nodes, with pinch-zoom and pan.
/// Fills whatever space it is given; positions come from normalised coordinates.
struct MapCanvasView: View {
    let map: StudyMap

    /// Space kept clear of the toolbar (top) and camera (bottom) when fitting.
    var insets = EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)

    @State private var scale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var drag: CGSize = .zero

    private static let gridSpacing: CGFloat = 28

    var body: some View {
        GeometryReader { proxy in
            // Draw edge to edge (under the sidebar and bars), but lay nodes out
            // inside the safe area so none start hidden.
            let safe = proxy.safeAreaInsets
            let full = CGSize(
                width: proxy.size.width + safe.leading + safe.trailing,
                height: proxy.size.height + safe.top + safe.bottom
            )
            let geo = MapGeometry(
                size: CGSize(
                    width: proxy.size.width - insets.leading - insets.trailing,
                    height: proxy.size.height - insets.top - insets.bottom
                ),
                origin: CGPoint(x: safe.leading + insets.leading, y: safe.top + insets.top),
                scale: MapGeometry.clampScale(scale * pinch),
                offset: CGSize(width: offset.width + drag.width, height: offset.height + drag.height)
            )
            let mostImportant = map.nodes.max(by: { $0.importance < $1.importance })

            ZStack(alignment: .topLeading) {
                dotGrid(offset: geo.offset)

                // Links
                Canvas { context, _ in
                    for link in map.links {
                        guard let a = link.from, let b = link.to else { continue }
                        let style = LinkStyle(strength: link.strength)
                        var path = Path()
                        path.move(to: geo.point(x: a.x, y: a.y))
                        path.addLine(to: geo.point(x: b.x, y: b.y))
                        context.stroke(path, with: .color(style.color.opacity(style.opacity)), style: style.strokeStyle)
                    }
                }
                .accessibilityHidden(true)

                // Nodes (drawn over links), smallest first so big ones sit on top.
                ForEach(map.nodes.sorted { $0.importance < $1.importance }) { node in
                    NodeView(
                        title: node.title,
                        importance: node.importance,
                        emphasised: node.persistentModelID == mostImportant?.persistentModelID
                    )
                    .position(geo.point(x: node.x, y: node.y))
                }
            }
            .frame(width: full.width, height: full.height)
            .contentShape(Rectangle())
            .gesture(panGesture.simultaneously(with: zoomGesture))
            .onTapGesture(count: 2) { resetView() }
            .ignoresSafeArea()
        }
        .background(KauriColor.background.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(map.name) map")
    }

    // MARK: Background

    private func dotGrid(offset: CGSize) -> some View {
        Canvas { context, size in
            let s = Self.gridSpacing
            // Grid moves with pan so the map feels like one surface.
            let ox = offset.width.truncatingRemainder(dividingBy: s)
            let oy = offset.height.truncatingRemainder(dividingBy: s)
            let dot = KauriColor.dotGrid
            var x = ox - s
            while x < size.width + s {
                var y = oy - s
                while y < size.height + s {
                    context.fill(Path(ellipseIn: CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4)), with: .color(dot))
                    y += s
                }
                x += s
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Gestures

    private var panGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($drag) { value, state, _ in state = value.translation }
            .onEnded { value in
                offset.width += value.translation.width
                offset.height += value.translation.height
            }
    }

    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .updating($pinch) { value, state, _ in state = value.magnification }
            .onEnded { value in scale = MapGeometry.clampScale(scale * value.magnification) }
    }

    private func resetView() {
        withAnimation(.spring(duration: 0.35)) {
            scale = 1
            offset = .zero
        }
    }
}

// MARK: - Previews

private struct MapCanvasPreview: View {
    @Query private var maps: [StudyMap]
    var body: some View {
        if let map = maps.first { MapCanvasView(map: map) }
    }
}

#Preview("iPad mini · portrait", traits: .fixedLayout(width: 744, height: 1133)) {
    MapCanvasPreview().modelContainer(.preview)
}
#Preview("iPad mini · landscape", traits: .fixedLayout(width: 1133, height: 744)) {
    MapCanvasPreview().modelContainer(.preview)
}
#Preview("iPad Pro 13 · portrait", traits: .fixedLayout(width: 1032, height: 1376)) {
    MapCanvasPreview().modelContainer(.preview)
}
#Preview("iPad Pro 13 · landscape", traits: .fixedLayout(width: 1376, height: 1032)) {
    MapCanvasPreview().modelContainer(.preview)
}
#Preview("Narrow split view", traits: .fixedLayout(width: 375, height: 1000)) {
    MapCanvasPreview().modelContainer(.preview)
}
