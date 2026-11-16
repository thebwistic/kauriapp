import SwiftUI
import SwiftData

/// Small card that opens next to a tapped node (its notch points at the node):
/// Rename, see its Questions, Delete.
struct NodeCard: View {
    let title: String
    /// e.g. "Strong · 3 links · 2 questions"
    let detail: String
    /// How many questions touched this node (shown on the Questions button).
    let questionCount: Int
    /// Edge + position of the pointer, from the placement maths. nil = no pointer.
    var notch: TipsOverlay.Notch? = nil
    let onRename: () -> Void
    let onQuestions: () -> Void
    let onDelete: () -> Void
    let onClose: () -> Void

    static let width: CGFloat = 300

    var body: some View {
        KauriCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .kauriFont(.cardTitle)
                            .foregroundStyle(KauriColor.ink)
                            .lineLimit(2)
                        Text(detail)
                            .kauriFont(.caption)
                            .foregroundStyle(KauriColor.muted)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 4)
                    KauriCloseButton(action: onClose)
                        .padding(.top, -6)
                        .padding(.trailing, -6)
                }

                HStack(spacing: 8) {
                    action("Rename", "pencil", action: onRename)
                    action(questionCount > 0 ? "Questions \(questionCount)" : "Questions",
                           "questionmark.bubble", action: onQuestions)
                    action("Delete", "trash", tint: KauriColor.linkFading, action: onDelete)
                }
                Label("Drag the node to move it", systemImage: "hand.draw")
                    .kauriFont(.caption)
                    .foregroundStyle(KauriColor.muted)
            }
        }
        .overlay { CardNotch(notch: notch) }
        .frame(width: Self.width)
    }

    private func action(_ title: String, _ icon: String, tint: Color = KauriColor.ink,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                Text(title).kauriFont(.caption).fontWeight(.medium)
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(KauriColor.surfaceSunk,
                        in: RoundedRectangle(cornerRadius: KauriMetrics.buttonRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: KauriMetrics.buttonRadius, style: .continuous)
                    .strokeBorder(KauriColor.hairlineSoft, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Where each node is on screen, so a card can open next to it.
struct NodeAnchorKey: PreferenceKey {
    static let defaultValue: [PersistentIdentifier: Anchor<CGRect>] = [:]
    static func reduce(value: inout [PersistentIdentifier: Anchor<CGRect>],
                       nextValue: () -> [PersistentIdentifier: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

#Preview {
    NodeCard(title: "Friction", detail: "Strong · 4 links · 2 questions", questionCount: 2,
             notch: .init(edge: .leading, position: 40),
             onRename: {}, onQuestions: {}, onDelete: {}, onClose: {})
        .padding(40)
        .background(KauriColor.background)
}
