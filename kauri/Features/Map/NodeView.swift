import SwiftUI

/// A concept dot: node green fill, 3pt surface border, hairline ring, soft shadow.
/// Diameter follows importance (16…30pt, as in the mockup).
struct NodeDot: View {
    let importance: Double

    static func diameter(for importance: Double) -> CGFloat {
        16 + 14 * CGFloat(min(max(importance, 0), 1))
    }

    var body: some View {
        let d = Self.diameter(for: importance)
        Circle()
            .fill(KauriColor.node)
            .overlay(Circle().strokeBorder(KauriColor.surface, lineWidth: 3))
            .background(Circle().inset(by: -1).fill(KauriColor.nodeRing))
            .frame(width: d, height: d)
            .shadow(color: KauriColor.node.opacity(0.14 + 0.04 * importance), radius: 4 + 2 * importance, y: 3 + importance)
    }
}

/// Dot with its label pill underneath, centred on the node's position.
struct NodeView: View {
    enum Mode { case normal, selected, dimmed }

    let title: String
    let importance: Double
    var emphasised = false
    var mode: Mode = .normal
    /// Briefly enlarges the dot (after a rating).
    var pop = false
    /// Picked up for dragging: slightly bigger, with a deeper shadow.
    var lifted = false
    /// Spoken after the title, e.g. "strong".
    var accessibilityStatus: String = ""

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let d = NodeDot.diameter(for: importance)
        let box = max(d, KauriMetrics.minTap)
        NodeDot(importance: importance)
            .scaleEffect(lifted ? 1.3 : (pop && !reduceMotion ? 1.35 : 1))
            .shadow(color: KauriColor.node.opacity(lifted ? 0.3 : 0), radius: 10, y: 6)
            .background {
                if mode == .selected {
                    // Amber selection ring, as in iPad-Capture.dc.html.
                    Circle()
                        .fill(KauriColor.amber.opacity(0.2))
                        .overlay(Circle().strokeBorder(KauriColor.amber, lineWidth: 2))
                        .frame(width: d + 32, height: d + 32)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .frame(width: box, height: box)
            .overlay(alignment: .top) {
                KauriLabelPill(text: title, emphasised: emphasised || mode == .selected)
                    .fixedSize()
                    // Sits just under the dot (or ring), like the mockups.
                    .offset(y: box / 2 + d / 2 + (mode == .selected ? 14 : 2))
            }
            .opacity(mode == .dimmed ? 0.4 : 1)
            .contentShape(Circle().inset(by: -8))
            .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.4), value: mode)
            .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.5), value: pop)
            .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.3), value: lifted)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(accessibilityStatus)
            .accessibilityAddTraits(mode == .selected ? .isSelected : [])
    }
}

#Preview {
    HStack(spacing: 80) {
        NodeView(title: "Friction", importance: 1, emphasised: true)
        NodeView(title: "Newton's 2nd law", importance: 0.7, mode: .selected)
        NodeView(title: "Circular motion", importance: 0, mode: .dimmed)
    }
    .padding(80)
    .background(KauriColor.background)
}
