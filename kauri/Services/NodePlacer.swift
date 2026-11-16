import CoreGraphics

/// Where a new dot goes. One simple, predictable rule (pure, unit tested):
///
/// 1. First dot: the centre.
/// 2. Linked to other dots (e.g. added from a question): next to them, on the side
///    with the most room.
/// 3. Otherwise: the biggest gap in and around the existing dots.
///
/// Positions are normalised 0…1. Nothing is ever placed on top of another dot
/// if there is any room left.
enum NodePlacer {
    /// Keep dots this far from the edge of the 0…1 space.
    static let margin: CGFloat = 0.05
    /// Dots closer than this look like they overlap.
    static let minGap: CGFloat = 0.09

    static func clamp(_ p: CGPoint) -> CGPoint {
        CGPoint(x: min(max(p.x, margin), 1 - margin), y: min(max(p.y, margin), 1 - margin))
    }

    static func spot(existing: [CGPoint], near anchors: [CGPoint] = []) -> CGPoint {
        guard !existing.isEmpty else { return CGPoint(x: 0.5, y: 0.5) }

        if !anchors.isEmpty {
            let c = centroid(anchors)
            // Rings around the linked dots, starting to the right, going clockwise.
            var best: (point: CGPoint, gap: CGFloat)?
            for radius in [0.14, 0.2, 0.28] as [CGFloat] {
                for step in 0..<12 {
                    let angle = CGFloat(step) * (.pi / 6)
                    let p = clamp(CGPoint(x: c.x + radius * cos(angle), y: c.y + radius * sin(angle)))
                    let gap = nearest(p, existing)
                    if gap > (best?.gap ?? -1) + 0.0001 { best = (p, gap) }
                }
                // Take the closest ring that has real room.
                if let best, best.gap >= minGap { return best.point }
            }
        }
        return biggestGap(existing)
    }

    /// The freest point on a grid over the dots' bounding box (grown a little),
    /// preferring spots near the middle of the dots when it's a tie.
    static func biggestGap(_ existing: [CGPoint]) -> CGPoint {
        let xs = existing.map(\.x), ys = existing.map(\.y)
        let grow: CGFloat = 0.2
        let minX = max(margin, xs.min()! - grow), maxX = min(1 - margin, xs.max()! + grow)
        let minY = max(margin, ys.min()! - grow), maxY = min(1 - margin, ys.max()! + grow)
        let c = centroid(existing)
        let n = 24   // fine enough to find any gap a dot fits in
        var best = clamp(c), bestGap: CGFloat = -1, bestToCentre = CGFloat.infinity
        for i in 0...n {
            for j in 0...n {
                let p = CGPoint(x: minX + (maxX - minX) * CGFloat(i) / CGFloat(n),
                                y: minY + (maxY - minY) * CGFloat(j) / CGFloat(n))
                let gap = nearest(p, existing)
                let toCentre = distance(p, c)
                if gap > bestGap + 0.0001 || (abs(gap - bestGap) <= 0.0001 && toCentre < bestToCentre) {
                    best = p; bestGap = gap; bestToCentre = toCentre
                }
            }
        }
        return best
    }

    static func centroid(_ points: [CGPoint]) -> CGPoint {
        let n = CGFloat(max(points.count, 1))
        return CGPoint(x: points.reduce(0) { $0 + $1.x } / n, y: points.reduce(0) { $0 + $1.y } / n)
    }

    static func nearest(_ p: CGPoint, _ points: [CGPoint]) -> CGFloat {
        points.map { distance(p, $0) }.min() ?? .infinity
    }

    static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}
