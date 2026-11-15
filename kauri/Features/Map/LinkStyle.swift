import SwiftUI

/// How a link is drawn for a given effective strength (0…1).
/// Strength is never colour-only: thickness and dashing change too.
struct LinkStyle: Equatable {
    var color: Color
    var lineWidth: CGFloat
    var opacity: Double
    var dashed: Bool
    var isStrong: Bool

    /// - Parameters:
    ///   - strength: effective (decayed) strength from StrengthEngine.
    ///   - threshold: green threshold for the map's strictness.
    init(strength: Double, threshold: Double = 0.5) {
        let s = min(max(strength, 0), 1)
        isStrong = s >= threshold
        color = isStrong ? KauriColor.linkStrong : KauriColor.linkFading
        lineWidth = 2 + 3 * s                     // 2pt (weak) … 5pt (strong)
        if isStrong {
            // Faint just above the line, solid when very strong.
            opacity = 0.3 + 0.7 * (s - threshold) / max(1 - threshold, 0.01)
        } else {
            // Weakest reds are the most visible: they need attention.
            opacity = 0.6 + 0.4 * (threshold - s) / max(threshold, 0.01)
        }
        dashed = s < threshold * 0.7
    }

    init(link: MapLink, now: Date) {
        self.init(strength: link.effectiveStrength(now: now),
                  threshold: StrengthEngine.greenThreshold(link.map?.strictness ?? .standard))
    }

    var strokeStyle: StrokeStyle {
        StrokeStyle(lineWidth: lineWidth, lineCap: .round, dash: dashed ? [6, 5] : [])
    }
}
