import SwiftUI
import SwiftData

/// The map: dot-grid canvas, links and concept nodes, with pinch-zoom and pan.
/// Fills whatever space it is given; positions come from normalised coordinates.
struct MapCanvasView: View {
    let map: StudyMap

    /// Extra space kept clear when laying out nodes (e.g. under a floating card).
    var insets = EdgeInsets()
    /// Non-nil while picking concepts for a question: selected nodes are ringed,
    /// the rest dimmed, and tapping a node calls `onTapNode`.
    var selection: Set<PersistentIdentifier>? = nil
    var onTapNode: ((Node) -> Void)? = nil
    /// Nodes that just got a result; they pop briefly.
    var popping: Set<PersistentIdentifier> = []
    /// Bump to cross-fade links to their new strengths.
    var linksVersion = 0

    @State private var scale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var drag: CGSize = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let gridSpacing: CGFloat = 28

    var body: some View {
        let now = Date()
        GeometryReader { proxy in
            // Draw edge to edge (under the sidebar and bars), but lay nodes out
            // inside the safe area so none start hidden.
            let safe = proxy.safeAreaInsets
            let full = CGSize(
                width: proxy.size.width + safe.leading + safe.trailing,
                height: proxy.size.height + safe.top + safe.bottom
            )
            // Margin so edge labels (centred under their dot) never get cut off,
            // even on iPad mini with large text.
            let hPad = min(64, proxy.size.width * 0.08), vPad: CGFloat = 24
            let geo = MapGeometry(
                size: CGSize(
                    width: max(1, proxy.size.width - insets.leading - insets.trailing - 2 * hPad),
                    height: max(1, proxy.size.height - insets.top - insets.bottom - 2 * vPad)
                ),
                origin: CGPoint(x: safe.leading + insets.leading + hPad, y: safe.top + insets.top + vPad),
                scale: MapGeometry.clampScale(scale * pinch),
                offset: CGSize(width: offset.width + drag.width, height: offset.height + drag.height)
            )
            let mostImportant = map.nodes.max(by: { $0.importance < $1.importance })

            ZStack(alignment: .topLeading) {
                dotGrid(offset: geo.offset)

                linksLayer(geo: geo, now: now)
                    .id(linksVersion)
                    .transition(.opacity)

                tipAnchors(geo: geo, now: now)

                // Nodes (drawn over links), smallest first so big ones sit on top.
                ForEach(map.nodes.sorted { $0.importance < $1.importance }) { node in
                    nodeView(node, emphasised: node.persistentModelID == mostImportant?.persistentModelID, now: now)
                        .position(geo.point(x: node.x, y: node.y))
                }
            }
            .frame(width: full.width, height: full.height)
            .contentShape(Rectangle())
            .gesture(panGesture.simultaneously(with: zoomGesture))
            .onTapGesture(count: 2) { resetView() }
            .ignoresSafeArea()
            .animation(reduceMotion ? nil : .spring(duration: 0.45), value: insets)
        }
        .background(KauriColor.background.ignoresSafeArea())
        .tipTarget(.map)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(map.name) map")
        .accessibilityValue(summary(now: now))
    }

    // MARK: Layers

    private func linksLayer(geo: MapGeometry, now: Date) -> some View {
        Canvas { context, _ in
            for link in map.links {
                guard let a = link.from, let b = link.to else { continue }
                let style = LinkStyle(link: link, now: now)
                var opacity = style.opacity
                if let selection,
                   !(selection.contains(a.persistentModelID) && selection.contains(b.persistentModelID)) {
                    opacity *= 0.4
                }
                var path = Path()
                path.move(to: geo.point(x: a.x, y: a.y))
                path.addLine(to: geo.point(x: b.x, y: b.y))
                context.stroke(path, with: .color(style.color.opacity(opacity)), style: style.strokeStyle)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func nodeView(_ node: Node, emphasised: Bool, now: Date) -> some View {
        let id = node.persistentModelID
        let mode: NodeView.Mode = {
            guard let selection else { return .normal }
            return selection.contains(id) ? .selected : .dimmed
        }()
        let view = NodeView(
            title: node.title,
            importance: node.importance,
            emphasised: emphasised,
            mode: mode,
            pop: popping.contains(id),
            accessibilityStatus: status(of: node, now: now)
        )
        if let onTapNode, selection != nil {
            view
                .onTapGesture { onTapNode(node) }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(mode == .selected ? "Removes it from this question." : "Adds it to this question.")
        } else {
            view
        }
    }

    /// Invisible boxes around the strongest green link and the most recent red one,
    /// for the info cards to spotlight.
    @ViewBuilder
    private func tipAnchors(geo: MapGeometry, now: Date) -> some View {
        let threshold = StrengthEngine.greenThreshold(map.strictness)
        let scored = map.links.compactMap { link -> (MapLink, Double)? in
            guard link.from != nil, link.to != nil else { return nil }
            return (link, link.effectiveStrength(now: now))
        }
        let strong = scored.filter { $0.1 >= threshold }.max { $0.1 < $1.1 }?.0
        let fading = scored.filter { $0.1 < threshold }.max { $0.1 < $1.1 }?.0
        if let strong { anchorBox(for: strong, geo: geo, target: .strongLink) }
        if let fading { anchorBox(for: fading, geo: geo, target: .fadingLink) }
    }

    private func anchorBox(for link: MapLink, geo: MapGeometry, target: TipTarget) -> some View {
        let a = geo.point(x: link.from!.x, y: link.from!.y)
        let b = geo.point(x: link.to!.x, y: link.to!.y)
        let rect = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
            .insetBy(dx: -40, dy: -30)   // include dots and labels
        return Color.clear
            .frame(width: rect.width, height: rect.height)
            .tipTarget(target)   // before .position, so the anchor is this box
            .position(x: rect.midX, y: rect.midY + 8)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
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
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Accessibility

    private func status(of node: Node, now: Date) -> String {
        guard !node.links.isEmpty else { return "No links yet" }
        let threshold = StrengthEngine.greenThreshold(map.strictness)
        return node.readiness(now: now) >= threshold ? "Strong" : "Fading"
    }

    private func summary(now: Date) -> String {
        let threshold = StrengthEngine.greenThreshold(map.strictness)
        let strong = map.links.filter { $0.effectiveStrength(now: now) >= threshold }.count
        let fading = map.links.count - strong
        return "\(strong) strong links, \(fading) fading"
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
