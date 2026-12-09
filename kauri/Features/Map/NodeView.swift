import SwiftUI

/// A node's dot: node green fill, 3pt surface border, outer ring, soft shadow.
/// Diameter = practice (NodeSizing). The outer ring turns red when the node is fading
/// or lapsed, so a big red node never reads as a success.
struct NodeDot: View {
    let importance: Double
    /// Map zoom: the dot is drawn this much bigger or smaller.
    var zoom: CGFloat = 1
    var mastery: MasteryEngine.Status = .weak
    private var neutral: Bool { mastery == .neutral }
    private var ringColor: Color {
        switch mastery {
        case .fading, .lapsed: KauriColor.linkFading
        default: KauriColor.nodeRing
        }
        
    }
    private var ringWidth: CGFloat {
        switch mastery {
        case .lapsed: 3
        case .fading: 2
        default: 1
        }
    }

    static func diameter(for importance: Double) -> CGFloat {
        NodeSizing.diameter(for: importance)
    }

    var body: some View {
        let d = Self.diameter(for: importance) * zoom
        Circle()
            .fill(neutral ? KauriColor.nodeRing : KauriColor.node)
            .overlay(Circle().strokeBorder(KauriColor.surface, lineWidth: 3))
            .background(Circle().inset(by: -ringWidth).fill(ringColor))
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
    var mastery: MasteryEngine.Status = .neutral
    /// Spoken after the title, e.g. "strong".
    var accessibilityStatus: String = ""
    /// Map zoom. Dots scale fully; labels follow within readable limits.
    var zoom: CGFloat = 1

    /// Labels scale with zoom but never smaller than 85% or bigger than 160%.
    static func labelScale(for zoom: CGFloat) -> CGFloat { min(max(zoom, 0.85), 1.6) }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let d = NodeDot.diameter(for: importance) * zoom
        let box = max(d, KauriMetrics.minTap)   // tap area never below 44pt
        let labelScale = Self.labelScale(for: zoom)
        NodeDot(importance: importance, zoom: zoom, mastery: mastery)
            .scaleEffect(lifted ? 1.3 : (pop && !reduceMotion ? 1.35 : 1))
            .shadow(color: KauriColor.node.opacity(lifted ? 0.3 : 0), radius: 10, y: 6)
            .background {
                if mode == .selected {
                    // Amber selection ring, as in iPad-Capture.dc.html.
                    Circle()
                        .fill(KauriColor.amber.opacity(0.2))
                        .overlay(Circle().strokeBorder(KauriColor.amber, lineWidth: 2))
                        .frame(width: d + 32 * min(zoom, 1.5), height: d + 32 * min(zoom, 1.5))
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .frame(width: box, height: box)
            .overlay(alignment: .top) {
                KauriLabelPill(text: title, emphasised: emphasised || mode == .selected)
                    .fixedSize()
                    .scaleEffect(labelScale, anchor: .top)
                    // Sits just under the dot (or ring), like the mockups.
                    .offset(y: box / 2 + d / 2 + (mode == .selected ? 14 * min(zoom, 1.5) : 2))
            }
            .opacity(mode == .dimmed ? 0.4 : 1)
            .contentShape(Circle().inset(by: -8))
            .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.4), value: mode)
            .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.5), value: pop)
            .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.3), value: lifted)
            // Growing after a question is a small reward: it eases up to its new size.
            .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.35), value: importance)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: mastery)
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
