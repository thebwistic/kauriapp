import SwiftUI
import SwiftData

/// The map: dot grid, links and concept nodes, with smooth pinch-zoom and pan.
///
/// - Pinch zooms around your fingers; past the limits it resists, then springs back.
/// - Drag pans, with a little glide when you let go.
/// - Double-tap zooms in there, or back out if already zoomed.
/// - Layout changes (sidebar, rotation, the capture card) glide instead of jumping.
struct MapCanvasView: View {
    let map: StudyMap

    /// Extra space kept clear for nodes (e.g. under a floating card).
    var insets = EdgeInsets()
    /// Non-nil while picking concepts for a question: selected nodes are ringed,
    /// the rest dimmed, and tapping a node calls `onTapNode`.
    var selection: Set<PersistentIdentifier>? = nil
    var onTapNode: ((Node) -> Void)? = nil
    /// Nodes that just got a result; they pop briefly.
    var popping: Set<PersistentIdentifier> = []
    /// Bump to cross-fade links to their new strengths.
    var linksVersion = 0
    /// Bump to zoom back out to the whole map.
    var resetSignal = 0

    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var gesture: GestureStart?
    @State private var lastAnchor: CGPoint?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Read in body so strengths are recomputed (decayed) when the app comes back.
    @Environment(\.scenePhase) private var scenePhase

    private struct GestureStart {
        var zoom: CGFloat
        var pan: CGSize
        var pinched = false
    }

    var body: some View {
        if map.modelContext == nil || map.isDeleted {
            // The map was just deleted; this view is on its way out. Never touch it.
            KauriColor.background.ignoresSafeArea()
        } else {
            content
        }
    }

    @ViewBuilder private var content: some View {
        // Read everything from the models here (not inside drawing closures),
        // so SwiftUI redraws when strengths or strictness change.
        let _ = scenePhase
        let now = Date()
        let threshold = StrengthEngine.greenThreshold(map.strictness)
        let links = linkItems(now: now, threshold: threshold)
        let nodes = nodeItems(now: now, threshold: threshold)
        let content = MapViewport.content(of: nodes.map(\.position))

        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            let full = CGSize(width: proxy.size.width + safe.leading + safe.trailing,
                              height: proxy.size.height + safe.top + safe.bottom)
            let area = MapViewport.layoutArea(
                full: full, safeLeading: safe.leading, safeTop: safe.top,
                safeTrailing: safe.trailing, safeBottom: safe.bottom,
                insetTop: insets.top, insetBottom: insets.bottom
            )

            MapContent(
                viewport: MapViewport(area: area, zoom: zoom, pan: pan, content: content),
                links: links,
                nodes: nodes,
                linksVersion: linksVersion,
                onTap: tapHandler
            )
            .frame(width: full.width, height: full.height)
            .contentShape(Rectangle())
            .gesture(dragAndZoom(area: area, content: content))
            .onTapGesture(count: 2, coordinateSpace: .local) { doubleTap(at: $0, area: area, content: content) }
            .animation(reduceMotion ? nil : .smooth(duration: 0.4), value: area)
            .ignoresSafeArea()
        }
        .background(KauriColor.background.ignoresSafeArea())
        .tipTarget(.map)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(map.name) map")
        .accessibilityValue(summary(links))
        .accessibilityAction(named: "Reset zoom") { reset() }
        .onChange(of: resetSignal) { _, _ in reset() }
    }

    // MARK: Data for drawing

    private func linkItems(now: Date, threshold: Double) -> [MapContent.LinkItem] {
        map.links.compactMap { link in
            guard let a = link.from, let b = link.to else { return nil }
            let strength = link.effectiveStrength(now: now)
            let dimmed = selection.map { !($0.contains(a.persistentModelID) && $0.contains(b.persistentModelID)) } ?? false
            return .init(
                id: link.persistentModelID,
                from: CGPoint(x: a.x, y: a.y), to: CGPoint(x: b.x, y: b.y),
                strength: strength,
                style: LinkStyle(strength: strength, threshold: threshold),
                dimmed: dimmed
            )
        }
    }

    private func nodeItems(now: Date, threshold: Double) -> [MapContent.NodeItem] {
        let top = map.nodes.max { $0.importance < $1.importance }?.persistentModelID
        return map.nodes
            .sorted { $0.importance < $1.importance }   // big ones drawn on top
            .map { node in
                let id = node.persistentModelID
                let mode: NodeView.Mode = selection.map { $0.contains(id) ? .selected : .dimmed } ?? .normal
                let status: String = node.links.isEmpty ? "No links yet"
                    : (node.readiness(now: now) >= threshold ? "Strong" : "Fading")
                return .init(id: id, title: node.title, position: CGPoint(x: node.x, y: node.y),
                             importance: node.importance, emphasised: id == top,
                             mode: mode, pop: popping.contains(id), status: status)
            }
    }

    private var tapHandler: ((PersistentIdentifier) -> Void)? {
        guard selection != nil, let onTapNode else { return nil }
        return { id in
            if let node = map.nodes.first(where: { $0.persistentModelID == id }) { onTapNode(node) }
        }
    }

    private func summary(_ links: [MapContent.LinkItem]) -> String {
        let strong = links.filter(\.style.isStrong).count
        return "\(strong) strong links, \(links.count - strong) fading"
    }

    // MARK: Gestures

    private func dragAndZoom(area: CGRect, content: CGRect) -> some Gesture {
        SimultaneousGesture(DragGesture(minimumDistance: 3), MagnifyGesture())
            .onChanged { value in
                var start = gesture ?? GestureStart(zoom: zoom, pan: pan)
                if let pinch = value.second {
                    // Zoom around the point between your fingers.
                    start.pinched = true
                    let z = MapViewport.rubberBandZoom(start.zoom * pinch.magnification)
                    zoom = z
                    pan = MapViewport.pan(keeping: pinch.startLocation, fromZoom: start.zoom,
                                          pan: start.pan, toZoom: z, area: area)
                    lastAnchor = pinch.startLocation
                } else if let drag = value.first, !start.pinched {
                    let p = CGSize(width: start.pan.width + drag.translation.width,
                                   height: start.pan.height + drag.translation.height)
                    pan = MapViewport.rubberBandPan(p, zoom: zoom, area: area, content: content)
                }
                // After a pinch, ignore the leftover finger until all lift (no jumps).
                gesture = start
            }
            .onEnded { value in
                let pinched = gesture?.pinched ?? false
                gesture = nil
                var glide = CGSize.zero
                if !pinched, let drag = value.first {
                    glide = CGSize(width: (drag.predictedEndTranslation.width - drag.translation.width) * 0.6,
                                   height: (drag.predictedEndTranslation.height - drag.translation.height) * 0.6)
                }
                settle(area: area, content: content, glide: glide)
            }
    }

    /// Springs zoom and pan back inside their limits, with any fling glide.
    private func settle(area: CGRect, content: CGRect, glide: CGSize = .zero) {
        let z = MapViewport.clampZoom(zoom)
        var p = pan
        if z != zoom, let anchor = lastAnchor {
            p = MapViewport.pan(keeping: anchor, fromZoom: zoom, pan: pan, toZoom: z, area: area)
        }
        p.width += glide.width
        p.height += glide.height
        p = MapViewport.clampPan(p, zoom: z, area: area, content: content)
        guard z != zoom || p != pan else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.5)) {
            zoom = z
            pan = p
        }
    }

    private func doubleTap(at location: CGPoint, area: CGRect, content: CGRect) {
        if zoom > 1.05 {
            reset()
        } else {
            let z: CGFloat = 2
            let p = MapViewport.clampPan(
                MapViewport.pan(keeping: location, fromZoom: zoom, pan: pan, toZoom: z, area: area),
                zoom: z, area: area, content: content)
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.4)) {
                zoom = z
                pan = p
            }
        }
    }

    private func reset() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.4)) {
            zoom = 1
            pan = .zero
        }
    }
}

// MARK: - Content (animatable)

/// Draws grid, links and nodes for a viewport. Animatable, so when the viewport
/// changes inside an animation every frame is redrawn: dots, links and grid move
/// together (no stretching, no lag between layers).
private struct MapContent: View, Animatable {
    struct LinkItem: Equatable {
        let id: PersistentIdentifier
        let from: CGPoint      // normalised
        let to: CGPoint
        let strength: Double
        let style: LinkStyle
        let dimmed: Bool
    }

    struct NodeItem: Equatable, Identifiable {
        let id: PersistentIdentifier
        let title: String
        let position: CGPoint  // normalised
        let importance: Double
        let emphasised: Bool
        let mode: NodeView.Mode
        let pop: Bool
        let status: String
    }

    var viewport: MapViewport
    let links: [LinkItem]
    let nodes: [NodeItem]
    let linksVersion: Int
    let onTap: ((PersistentIdentifier) -> Void)?

    var animatableData: AnimatablePair<AnimatablePair<CGRect.AnimatableData, CGFloat>, CGSize.AnimatableData> {
        get { .init(.init(viewport.area.animatableData, viewport.zoom), viewport.pan.animatableData) }
        set {
            viewport.area.animatableData = newValue.first.first
            viewport.zoom = newValue.first.second
            viewport.pan.animatableData = newValue.second
        }
    }

    var body: some View {
        let vp = viewport
        ZStack(alignment: .topLeading) {
            DotGrid(viewport: vp)

            linksCanvas(vp)
                .id(linksVersion)
                .transition(.opacity)

            tipAnchors(vp)

            ForEach(nodes) { node in
                nodeView(node)
                    .position(vp.point(x: node.position.x, y: node.position.y))
            }
        }
    }

    private func linksCanvas(_ vp: MapViewport) -> some View {
        Canvas { context, _ in
            for link in links {
                var path = Path()
                path.move(to: vp.point(x: link.from.x, y: link.from.y))
                path.addLine(to: vp.point(x: link.to.x, y: link.to.y))
                let opacity = link.style.opacity * (link.dimmed ? 0.4 : 1)
                context.stroke(path, with: .color(link.style.color.opacity(opacity)), style: link.style.strokeStyle)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func nodeView(_ node: NodeItem) -> some View {
        let view = NodeView(title: node.title, importance: node.importance, emphasised: node.emphasised,
                            mode: node.mode, pop: node.pop, accessibilityStatus: node.status)
        if let onTap {
            view
                .onTapGesture { onTap(node.id) }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(node.mode == .selected ? "Removes it from this question." : "Adds it to this question.")
        } else {
            view
        }
    }

    /// Invisible boxes around the strongest green link and the strongest red one,
    /// for the info cards to spotlight.
    @ViewBuilder
    private func tipAnchors(_ vp: MapViewport) -> some View {
        let strong = links.filter(\.style.isStrong).max { $0.strength < $1.strength }
        let fading = links.filter { !$0.style.isStrong }.max { $0.strength < $1.strength }
        if let strong { anchorBox(strong, vp, .strongLink) }
        if let fading { anchorBox(fading, vp, .fadingLink) }
    }

    private func anchorBox(_ link: LinkItem, _ vp: MapViewport, _ target: TipTarget) -> some View {
        let a = vp.point(x: link.from.x, y: link.from.y)
        let b = vp.point(x: link.to.x, y: link.to.y)
        let rect = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
            .insetBy(dx: -40, dy: -30)   // include dots and labels
        return Color.clear
            .frame(width: rect.width, height: rect.height)
            .tipTarget(target)            // before .position, so the anchor is this box
            .position(x: rect.midX, y: rect.midY + 8)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Background dots that move and scale with the map. Density stays even at any zoom:
/// in-between dots fade in as you zoom, so there are no jumps.
private struct DotGrid: View {
    let viewport: MapViewport
    static let spacing: CGFloat = 28

    var body: some View {
        Canvas { context, size in
            let level = log2(max(viewport.zoom, 0.01))
            let f = level - floor(level)                         // 0…1 within a doubling
            let step = Self.spacing * pow(2, f)                  // 28…56
            let origin = viewport.point(x: 0.5, y: 0.5)          // grid follows the map
            let ox = origin.x.truncatingRemainder(dividingBy: step)
            let oy = origin.y.truncatingRemainder(dividingBy: step)
            let half = step / 2
            let dot = KauriColor.dotGrid
            let r: CGFloat = 1.2

            var x = ox - step
            while x < size.width + step {
                var y = oy - step
                while y < size.height + step {
                    context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(dot))
                    if f > 0.01 {
                        // In-between dots, fading in as the grid spreads out.
                        let mid = dot.opacity(f)
                        for (dx, dy) in [(half, 0.0), (0.0, half), (half, half)] {
                            context.fill(Path(ellipseIn: CGRect(x: x + dx - r, y: y + dy - r, width: 2 * r, height: 2 * r)), with: .color(mid))
                        }
                    }
                    y += step
                }
                x += step
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
#Preview("iPad Pro 13 · landscape", traits: .fixedLayout(width: 1376, height: 1032)) {
    MapCanvasPreview().modelContainer(.preview)
}
#Preview("Narrow split view", traits: .fixedLayout(width: 375, height: 1000)) {
    MapCanvasPreview().modelContainer(.preview)
}
