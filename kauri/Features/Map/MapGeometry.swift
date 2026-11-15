import CoreGraphics

/// Converts normalised (0…1) node positions to points for the current view size,
/// zoom and pan. Pure value type so it is easy to reason about and test.
///
/// Zoom spreads node *positions* apart; nodes and labels keep their size,
/// so the map stays legible on every iPad.
struct MapGeometry {
    /// Area the normalised 0…1 space maps onto…
    var size: CGSize
    /// …and where that area's top-left sits in the drawing space.
    var origin: CGPoint = .zero
    var scale: CGFloat = 1
    var offset: CGSize = .zero

    static let minScale: CGFloat = 0.6
    static let maxScale: CGFloat = 3

    /// Point on screen for a normalised position.
    func point(x: Double, y: Double) -> CGPoint {
        let cx = size.width / 2, cy = size.height / 2
        let px = CGFloat(x) * size.width, py = CGFloat(y) * size.height
        return CGPoint(
            x: origin.x + cx + (px - cx) * scale + offset.width,
            y: origin.y + cy + (py - cy) * scale + offset.height
        )
    }

    static func clampScale(_ s: CGFloat) -> CGFloat {
        min(max(s, minScale), maxScale)
    }
}
