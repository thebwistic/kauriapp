import CoreGraphics

/// Pure maths for placing the map on screen. No SwiftUI state, so it is unit tested.
///
/// Nodes live in a fixed-aspect "world" (from the mockup's map area). The world is
/// aspect-fitted into the available area, so the map keeps its shape whatever the
/// window size (no stretching when the sidebar opens or the iPad rotates).
/// Zoom spreads node *positions* apart; dots and labels keep their size.
struct MapViewport: Equatable {
    /// World size in points at zoom 1 before fitting (mockup map area 894 × 834).
    static let world = CGSize(width: 1000, height: 933)
    static let minZoom: CGFloat = 0.6
    static let maxZoom: CGFloat = 4

    /// Where nodes may be laid out, in the map view's own coordinates.
    var area: CGRect
    var zoom: CGFloat = 1
    var pan: CGSize = .zero
    /// The part of the world (normalised 0…1) that holds the map's dots; this is
    /// what gets fitted, so the map fills the space in any orientation.
    var content = CGRect(x: 0, y: 0, width: 1, height: 1)

    /// World → screen scale at zoom 1: aspect-fit the content into the area.
    var fit: CGFloat { Self.fit(content: content, area: area) }

    var scale: CGFloat { fit * zoom }

    static func fit(content: CGRect, area: CGRect) -> CGFloat {
        let w = max(content.width, 0.05) * world.width
        let h = max(content.height, 0.05) * world.height
        let wholeWorld = min(area.width / world.width, area.height / world.height)
        // Don't blow a tiny cluster of dots up enormously.
        return max(0.01, min(area.width / w, area.height / h, wholeWorld * 2.5))
    }

    /// Screen point for a normalised (0…1) position.
    func point(x: Double, y: Double) -> CGPoint {
        let wx = (CGFloat(x) - content.midX) * Self.world.width
        let wy = (CGFloat(y) - content.midY) * Self.world.height
        return CGPoint(x: area.midX + wx * scale + pan.width,
                       y: area.midY + wy * scale + pan.height)
    }

    /// The normalised (0…1) position under a screen point. Inverse of `point(x:y:)`.
    func normalized(from screen: CGPoint) -> CGPoint {
        let s = max(scale, 0.0001)
        return CGPoint(x: (screen.x - area.midX - pan.width) / (s * Self.world.width) + content.midX,
                       y: (screen.y - area.midY - pan.height) / (s * Self.world.height) + content.midY)
    }

    /// Bounding box of the dots, padded for labels. Whole world when there are none.
    static func content(of points: [CGPoint]) -> CGRect {
        guard let first = points.first else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        var r = CGRect(origin: first, size: .zero)
        for p in points.dropFirst() { r = r.union(CGRect(origin: p, size: .zero)) }
        // Room for the label under each dot and a little breathing space.
        r = r.insetBy(dx: -0.07, dy: -0.06)
        r.size.height += 0.04
        // Keep a sensible minimum so 1–2 dots don't fill the screen.
        let minSide: CGFloat = 0.3
        if r.width < minSide { r = r.insetBy(dx: -(minSide - r.width) / 2, dy: 0) }
        if r.height < minSide { r = r.insetBy(dx: 0, dy: -(minSide - r.height) / 2) }
        return r
    }

    // MARK: Layout

    /// The node area: the full view minus safe areas, extra insets (e.g. a card) and
    /// a margin so edge labels never get cut off.
    static func layoutArea(full: CGSize, safeLeading: CGFloat, safeTop: CGFloat,
                           safeTrailing: CGFloat, safeBottom: CGFloat,
                           insetTop: CGFloat = 0, insetBottom: CGFloat = 0) -> CGRect {
        let usableWidth = full.width - safeLeading - safeTrailing
        let hPad = min(64, max(0, usableWidth) * 0.08)
        let vPad: CGFloat = 28
        let rect = CGRect(
            x: safeLeading + hPad,
            y: safeTop + insetTop + vPad,
            width: usableWidth - 2 * hPad,
            height: full.height - safeTop - safeBottom - insetTop - insetBottom - 2 * vPad
        )
        return CGRect(x: rect.minX, y: rect.minY, width: max(1, rect.width), height: max(1, rect.height))
    }

    // MARK: Zoom

    /// New pan so the world point under `anchor` stays under it when zoom changes.
    static func pan(keeping anchor: CGPoint, fromZoom z0: CGFloat, pan p0: CGSize,
                    toZoom z1: CGFloat, area: CGRect) -> CGSize {
        let k = z1 / max(z0, 0.0001)
        let dx = anchor.x - area.midX, dy = anchor.y - area.midY
        return CGSize(width: dx - (dx - p0.width) * k,
                      height: dy - (dy - p0.height) * k)
    }

    /// Soft resistance past the zoom limits (springs back when the pinch ends).
    static func rubberBandZoom(_ z: CGFloat) -> CGFloat {
        if z > maxZoom { return maxZoom * pow(z / maxZoom, 0.25) }
        if z < minZoom { return minZoom * pow(z / minZoom, 0.25) }
        return z
    }

    static func clampZoom(_ z: CGFloat) -> CGFloat { min(max(z, minZoom), maxZoom) }

    // MARK: Pan

    /// How far the map may be panned: always keeps part of it on screen.
    static func panLimit(zoom: CGFloat, area: CGRect,
                         content: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)) -> CGSize {
        let fit = fit(content: content, area: area)
        let w = content.width * world.width * fit * zoom
        let h = content.height * world.height * fit * zoom
        return CGSize(width: max(0, (w - area.width) / 2) + area.width * 0.4,
                      height: max(0, (h - area.height) / 2) + area.height * 0.4)
    }

    static func clampPan(_ p: CGSize, zoom: CGFloat, area: CGRect,
                         content: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)) -> CGSize {
        let limit = panLimit(zoom: zoom, area: area, content: content)
        return CGSize(width: min(max(p.width, -limit.width), limit.width),
                      height: min(max(p.height, -limit.height), limit.height))
    }

    /// Soft resistance past the pan limits while dragging.
    static func rubberBandPan(_ p: CGSize, zoom: CGFloat, area: CGRect,
                              content: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)) -> CGSize {
        let c = clampPan(p, zoom: zoom, area: area, content: content)
        return CGSize(width: c.width + (p.width - c.width) * 0.3,
                      height: c.height + (p.height - c.height) * 0.3)
    }
}
