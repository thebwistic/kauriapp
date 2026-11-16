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
    /// Nodes drawn with the amber ring (picked for a question, or being edited).
    var selection: Set<PersistentIdentifier>? = nil
    /// Dim everything that isn't selected (while picking concepts for a question).
    var dimOthers = true
    /// The node whose card is open: its screen position is reported (NodeAnchorKey)
    /// and it can be dragged straight away, without press-and-hold.
    var focusedNode: PersistentIdentifier? = nil
    var onTapNode: ((Node) -> Void)? = nil
    /// Press-and-hold a dot, then drag: called with its new normalised position on drop.
    var onMoveNode: ((Node, CGPoint) -> Void)? = nil
    /// Press-and-hold empty space: called with that spot's normalised position.
    var onLongPressEmpty: ((CGPoint) -> Void)? = nil
    /// A single tap on empty space.
    var onTapEmpty: (() -> Void)? = nil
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
    /// One finger down on empty map: used to spot a long-press or a double-tap.
    @State private var touch: Touch?
    @State private var lastTap: (time: Date, location: CGPoint)?
    /// A dot being dragged: where it is now, and the fit frozen at pick-up so the
    /// map doesn't rescale under your finger.
    @State private var nodeDrag: NodeDrag?
    /// How the map is fitted to its nodes. Set when the map opens, when nodes are added
    /// or removed, or on reset. Moving a node never changes it: the map stays put under
    /// the student's hands.
    @State private var fit: CGRect?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Read in body so strengths are recomputed (decayed) when the app comes back.
    @Environment(\.scenePhase) private var scenePhase

    private struct GestureStart {
        var zoom: CGFloat
        var pan: CGSize
        var pinched = false
    }

    private struct Touch {
        let id = UUID()
        let began = Date()
        let location: CGPoint
        var moved = false
        var fired = false
    }

    private struct NodeDrag {
        let id: PersistentIdentifier
        let start: CGPoint       // normalised, at pick-up
        var current: CGPoint     // normalised, live
        let content: CGRect      // frozen fit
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
        let strictness = map.strictness
        let positions = nodePositions()
        let links = linkItems(now: now, strictness: strictness, positions: positions)
        let nodes = nodeItems(now: now, positions: positions)
        let content = fit ?? MapViewport.content(of: map.nodes.map { CGPoint(x: $0.x, y: $0.y) })
        let nodeIDs = map.nodes.map(\.persistentModelID)

        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            let full = CGSize(width: proxy.size.width + safe.leading + safe.trailing,
                              height: proxy.size.height + safe.top + safe.bottom)
            let area = MapViewport.layoutArea(
                full: full, safeLeading: safe.leading, safeTop: safe.top,
                safeTrailing: safe.trailing, safeBottom: safe.bottom,
                insetTop: insets.top, insetBottom: insets.bottom
            )

            let viewport = MapViewport(area: area, zoom: zoom, pan: pan, content: content)
            MapContent(
                viewport: viewport,
                links: links,
                nodes: nodes,
                linksVersion: linksVersion,
                onTap: tapHandler,
                canDrag: onMoveNode != nil,
                focusedNode: focusedNode,
                onLift: { id in lift(id, content: content) },
                onDrag: { id, translation in drag(id, by: translation, viewport: viewport) },
                onDrop: { id in drop(id) }
            )
            .frame(width: full.width, height: full.height)
            .contentShape(Rectangle())
            .gesture(dragAndZoom(area: area, content: content)
                .simultaneously(with: touchTracker(viewport: viewport)))
            .animation(reduceMotion ? nil : .smooth(duration: 0.4), value: area)
            .animation(reduceMotion ? nil : .smooth(duration: 0.4), value: content)
            .sensoryFeedback(.impact(weight: .light), trigger: nodeDrag?.id)
            .ignoresSafeArea()
        }
        .background(KauriColor.background.ignoresSafeArea())
        .tipTarget(.map)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(map.name) map")
        .accessibilityValue(summary(links))
        .accessibilityAction(named: "Reset zoom") { reset() }
        .onChange(of: resetSignal) { _, _ in reset() }
        // Refit only when the set of nodes changes (never when one is moved).
        .onChange(of: nodeIDs) { _, _ in refit() }
        .onAppear { if fit == nil { fit = liveContent() } }
    }

    // MARK: Data for drawing

    /// Where each dot is right now (a dragged dot follows the finger).
    private func nodePositions() -> [PersistentIdentifier: CGPoint] {
        var result: [PersistentIdentifier: CGPoint] = [:]
        for node in map.nodes { result[node.persistentModelID] = CGPoint(x: node.x, y: node.y) }
        if let nodeDrag { result[nodeDrag.id] = nodeDrag.current }
        return result
    }

    /// A link shows the weaker of its two nodes (MasteryEngine.linkStatus).
    private func linkItems(now: Date, strictness: Strictness,
                           positions: [PersistentIdentifier: CGPoint]) -> [MapContent.LinkItem] {
        map.links.compactMap { link in
            guard let a = link.from, let b = link.to,
                  let pa = positions[a.persistentModelID], let pb = positions[b.persistentModelID] else { return nil }
            let status = MasteryEngine.linkStatus(a.mastery, b.mastery, now: now, strictness: strictness)
            // Recall of the weaker end, used to pick which link the tips point at.
            let strength = min(MasteryEngine.retrievability(a.mastery, now: now, strictness: strictness),
                               MasteryEngine.retrievability(b.mastery, now: now, strictness: strictness))
            let dimmed = dimOthers
                && (selection.map { !($0.contains(a.persistentModelID) && $0.contains(b.persistentModelID)) } ?? false)
            return .init(
                id: link.persistentModelID,
                from: pa, to: pb,
                strength: strength,
                style: LinkStyle(status: status),
                dimmed: dimmed
            )
        }
    }

    private func nodeItems(now: Date,
                           positions: [PersistentIdentifier: CGPoint]) -> [MapContent.NodeItem] {
        let sized = map.nodes.map { ($0, $0.displayImportance) }
        // The biggest dot's label is bold, but only when one dot clearly stands out.
        let biggest = sized.map(\.1).max() ?? 0
        let top = (biggest > 0 && sized.filter { $0.1 == biggest }.count == 1)
            ? sized.first { $0.1 == biggest }?.0.persistentModelID : nil
        return sized
            .sorted { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0.title < $1.0.title }   // big ones drawn on top
            .map { node, importance in
                let id = node.persistentModelID
                let mode: NodeView.Mode = selection.map {
                    $0.contains(id) ? .selected : (dimOthers ? .dimmed : .normal)
                } ?? .normal
                let mastery = node.status(now: now)
                return .init(id: id, title: node.title,
                             position: positions[id] ?? CGPoint(x: node.x, y: node.y),
                             importance: importance, emphasised: id == top,
                             mode: mode, pop: popping.contains(id), lifted: nodeDrag?.id == id,
                             mastery: mastery, status: mastery.label)
            }
    }

    private var tapHandler: ((PersistentIdentifier) -> Void)? {
        guard let onTapNode else { return nil }
        return { id in
            if let node = map.nodes.first(where: { $0.persistentModelID == id }) { onTapNode(node) }
        }
    }

    private func summary(_ links: [MapContent.LinkItem]) -> String {
        let strong = links.filter(\.style.isStrong).count
        let red = links.filter(\.style.isRed).count
        return "\(strong) strong links, \(red) fading"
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
                } else if let drag = value.first, !start.pinched, touch?.fired != true {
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
                if !pinched, touch?.fired != true, let drag = value.first {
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

    // MARK: Long-press and double-tap on empty map

    /// Watches a single finger from touch-down, so we know *where* a long-press or
    /// double-tap happened. (Touches on dots never get here: dots handle their own.)
    private func touchTracker(viewport: MapViewport) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                if touch == nil {
                    let t = Touch(location: value.startLocation)
                    touch = t
                    guard onLongPressEmpty != nil else { return }
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(500))
                        // Still the same finger, still down, hasn't moved, not a pinch.
                        guard let now = touch, now.id == t.id, !now.moved, gesture?.pinched != true else { return }
                        touch?.fired = true
                        onLongPressEmpty?(NodePlacer.clamp(viewport.normalized(from: t.location)))
                    }
                } else if let t = touch, !t.moved,
                          hypot(value.location.x - t.location.x, value.location.y - t.location.y) > 8 {
                    touch?.moved = true
                }
            }
            .onEnded { value in
                defer { touch = nil }
                guard let t = touch, !t.moved, !t.fired, gesture?.pinched != true,
                      Date().timeIntervalSince(t.began) < 0.3 else { lastTap = nil; return }
                // A quick tap. Two close together = double-tap.
                if let last = lastTap, Date().timeIntervalSince(last.time) < 0.4,
                   hypot(last.location.x - t.location.x, last.location.y - t.location.y) < 40 {
                    lastTap = nil
                    doubleTap(at: t.location, area: viewport.area, content: viewport.content)
                } else {
                    lastTap = (Date(), t.location)
                    onTapEmpty?()
                }
            }
    }

    // MARK: Dragging a dot

    private func lift(_ id: PersistentIdentifier, content: CGRect) {
        guard nodeDrag == nil, let node = map.nodes.first(where: { $0.persistentModelID == id }) else { return }
        let p = CGPoint(x: node.x, y: node.y)
        nodeDrag = NodeDrag(id: id, start: p, current: p, content: content)
    }

    private func drag(_ id: PersistentIdentifier, by translation: CGSize, viewport: MapViewport) {
        guard var d = nodeDrag, d.id == id else { return }
        let s = max(viewport.scale, 0.0001)
        d.current = NodePlacer.clamp(CGPoint(
            x: d.start.x + translation.width / (s * MapViewport.world.width),
            y: d.start.y + translation.height / (s * MapViewport.world.height)))
        nodeDrag = d
    }

    private func drop(_ id: PersistentIdentifier) {
        guard let d = nodeDrag, d.id == id else { return }
        if d.current != d.start, let node = map.nodes.first(where: { $0.persistentModelID == id }) {
            onMoveNode?(node, d.current)
        }
        nodeDrag = nil   // fit unfreezes; the map glides to its new shape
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

    private func liveContent() -> CGRect {
        MapViewport.content(of: map.nodes.map { CGPoint(x: $0.x, y: $0.y) })
    }

    private func refit() {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.4)) { fit = liveContent() }
    }

    private func reset() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.4)) {
            fit = liveContent()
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
        let lifted: Bool
        let mastery: MasteryEngine.Status
        let status: String
    }

    var viewport: MapViewport
    let links: [LinkItem]
    let nodes: [NodeItem]
    let linksVersion: Int
    let onTap: ((PersistentIdentifier) -> Void)?
    var canDrag = false
    var focusedNode: PersistentIdentifier? = nil
    var onLift: (PersistentIdentifier) -> Void = { _ in }
    var onDrag: (PersistentIdentifier, CGSize) -> Void = { _, _ in }
    var onDrop: (PersistentIdentifier) -> Void = { _ in }

    typealias Pair = AnimatablePair
    var animatableData: Pair<Pair<Pair<CGRect.AnimatableData, CGFloat>, CGSize.AnimatableData>, CGRect.AnimatableData> {
        get {
            .init(.init(.init(viewport.area.animatableData, viewport.zoom), viewport.pan.animatableData),
                  viewport.content.animatableData)
        }
        set {
            viewport.area.animatableData = newValue.first.first.first
            viewport.zoom = newValue.first.first.second
            viewport.pan.animatableData = newValue.first.second
            viewport.content.animatableData = newValue.second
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
                    .anchorPreference(key: NodeAnchorKey.self, value: .bounds) {
                        node.id == focusedNode ? [node.id: $0] : [:]
                    }
                    .position(vp.point(x: node.position.x, y: node.position.y))
                    .zIndex(node.lifted ? 1 : 0)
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
                            mode: node.mode, pop: node.pop, lifted: node.lifted,
                            mastery: node.mastery,
                            accessibilityStatus: node.status,
                            zoom: viewport.zoom)
        if let onTap {
            view
                .onTapGesture { onTap(node.id) }
                .gesture(dragGesture(node.id), including: canDrag ? .all : .subviews)
                .accessibilityAddTraits(.isButton)
        } else {
            view
        }
    }

    /// The focused node drags at once; any other needs press-and-hold first
    /// (so a normal drag still pans the map).
    private func dragGesture(_ id: PersistentIdentifier) -> AnyGesture<Void> {
        if id == focusedNode {
            return AnyGesture(DragGesture(minimumDistance: 6, coordinateSpace: .global)
                .onChanged { value in
                    onLift(id)
                    onDrag(id, value.translation)
                }
                .onEnded { _ in onDrop(id) }
                .map { _ in () })
        }
        return AnyGesture(liftAndDrag(id).map { _ in () })
    }

    /// Press and hold a node to pick it up, then drag it.
    private func liftAndDrag(_ id: PersistentIdentifier) -> some Gesture {
        LongPressGesture(minimumDuration: 0.25)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                onLift(id)
                if let drag { onDrag(id, drag.translation) }
            }
            .onEnded { _ in onDrop(id) }
    }

    /// Invisible markers at the middle of the strongest green link and the strongest
    /// red one, for the info cards to point at.
    @ViewBuilder
    private func tipAnchors(_ vp: MapViewport) -> some View {
        let strong = links.filter(\.style.status.isGreen)
            .max { ($0.style.status, $0.strength) < ($1.style.status, $1.strength) }
        let fading = links.filter(\.style.isRed).max { $0.strength < $1.strength }
        if let strong { anchor(strong, vp, .strongLink) }
        if let fading { anchor(fading, vp, .fadingLink) }
    }

    private func anchor(_ link: LinkItem, _ vp: MapViewport, _ target: TipTarget) -> some View {
        let a = vp.point(x: link.from.x, y: link.from.y)
        let b = vp.point(x: link.to.x, y: link.to.y)
        return Color.clear
            .frame(width: 8, height: 8)
            .tipTarget(target)            // before .position, so the anchor is this marker
            .position(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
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
