import SwiftUI

/// How a link is drawn. A link shows the *weaker* of its two nodes (MasteryEngine.linkStatus).
/// Never colour-only: every state also differs in thickness or dashing.
///
/// | state    | colour | line                 |
/// |----------|--------|----------------------|
/// | neutral  | pale   | thin, solid, faint   |
/// | weak     | green  | thin, solid          |
/// | strong   | green  | thick, solid         |
/// | fading   | red    | thin, dashed         |
/// | lapsed   | red    | medium, dashed       |
struct LinkStyle: Equatable {
    var color: Color
    var lineWidth: CGFloat
    var opacity: Double
    var dashed: Bool
    var status: MasteryEngine.Status

    var isStrong: Bool { status == .strong }
    var isRed: Bool { status == .fading || status == .lapsed }

    init(status: MasteryEngine.Status) {
        self.status = status
        switch status {
        case .neutral: color = KauriColor.nodeRing;   lineWidth = 1.5; opacity = 0.9;  dashed = false
        case .weak:    color = KauriColor.linkStrong; lineWidth = 2.5; opacity = 0.55; dashed = false
        case .strong:  color = KauriColor.linkStrong; lineWidth = 4.5; opacity = 1;    dashed = false
        case .fading:  color = KauriColor.linkFading; lineWidth = 2;   opacity = 0.75; dashed = true
        case .lapsed:  color = KauriColor.linkFading; lineWidth = 3;   opacity = 1;    dashed = true
        }
    }

    var strokeStyle: StrokeStyle {
        StrokeStyle(lineWidth: lineWidth, lineCap: .round, dash: dashed ? [6, 5] : [])
    }
}
