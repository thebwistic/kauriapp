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

    // MARK: Growing nodes

    /// How far apart two nodes of these sizes (0…1) need to be so they don't overlap.
    static func requiredGap(_ a: Double, _ b: Double) -> CGFloat {
        0.07 + 0.02 * CGFloat(min(max(a, 0), 1) + min(max(b, 0), 1))
    }

    /// When nodes grow, pushes any neighbour that now overlaps straight away from the
    /// grown node, just far enough. Grown nodes stay where the student put them; nodes
    /// with room don't move. Returns only the nodes that moved.
    static func nudgeApart<K: Hashable>(points: [K: CGPoint], sizes: [K: Double], grown: Set<K>) -> [K: CGPoint] {
        var current = points
        var moved: [K: CGPoint] = [:]
        for g in grown {
            guard let gp = current[g] else { continue }
            for (k, kp) in current where k != g && !grown.contains(k) {
                let need = requiredGap(sizes[g] ?? 0, sizes[k] ?? 0)
                let d = distance(gp, kp)
                guard d < need else { continue }
                let dir = d > 0.0001 ? CGPoint(x: (kp.x - gp.x) / d, y: (kp.y - gp.y) / d) : CGPoint(x: 1, y: 0)
                let p = clamp(CGPoint(x: gp.x + dir.x * need, y: gp.y + dir.y * need))
                current[k] = p
                moved[k] = p
            }
        }
        return moved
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
