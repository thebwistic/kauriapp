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
    let title: String
    let importance: Double
    var emphasised = false

    var body: some View {
        let d = NodeDot.diameter(for: importance)
        NodeDot(importance: importance)
            .frame(width: max(d, KauriMetrics.minTap), height: max(d, KauriMetrics.minTap))
            .overlay(alignment: .top) {
                KauriLabelPill(text: title, emphasised: emphasised)
                    .fixedSize()
                    // Sits just under the dot, like the mockup.
                    .offset(y: max(d, KauriMetrics.minTap) / 2 + d / 2 + 2)
            }
            .contentShape(Circle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
    }
}

#Preview {
    HStack(spacing: 60) {
        NodeView(title: "Friction", importance: 1, emphasised: true)
        NodeView(title: "Newton's 2nd law", importance: 0.7)
        NodeView(title: "Circular motion", importance: 0)
    }
    .padding(60)
    .background(KauriColor.background)
}
