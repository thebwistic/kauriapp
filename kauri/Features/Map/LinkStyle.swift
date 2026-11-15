import SwiftUI

/// How a link is drawn for a given strength (0…1).
/// Strength is never colour-only: thickness and dashing change too.
///
/// TEMPORARY: uses the stored strength with a fixed threshold.
/// Build step 5 (StrengthEngine) will supply decayed strength and the
/// strictness-based threshold.
struct LinkStyle: Equatable {
    var color: Color
    var lineWidth: CGFloat
    var opacity: Double
    var dashed: Bool

    static let greenThreshold = 0.5
    static let dashedBelow = 0.35

    init(strength: Double) {
        let s = min(max(strength, 0), 1)
        let strong = s >= Self.greenThreshold
        color = strong ? KauriColor.linkStrong : KauriColor.linkFading
        lineWidth = 2 + 3 * s                // 2pt (weak) … 5pt (strong)
        opacity = strong ? 0.3 + 0.7 * (s - 0.5) / 0.5 : 0.6 + 0.4 * (0.5 - s) / 0.5
        dashed = s < Self.dashedBelow
    }

    var isStrong: Bool { color == KauriColor.linkStrong }

    var strokeStyle: StrokeStyle {
        StrokeStyle(lineWidth: lineWidth, lineCap: .round, dash: dashed ? [6, 5] : [])
    }
}
