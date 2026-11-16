import SwiftUI

/// Floating card for a tapped dot: rename, merge into another dot, delete.
/// In merge mode it just asks you to tap the dot to merge into.
struct NodeCard: View {
    let title: String
    /// e.g. "Strong · 3 links · 2 questions"
    let detail: String
    let isMerging: Bool
    /// Merge needs another dot to merge into.
    let canMerge: Bool
    let onRename: () -> Void
    let onMerge: () -> Void
    let onCancelMerge: () -> Void
    let onDelete: () -> Void
    let onClose: () -> Void

    var body: some View {
        KauriCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .kauriFont(.cardTitle)
                            .foregroundStyle(KauriColor.ink)
                            .lineLimit(1)
                        Text(isMerging ? "Tap the dot to merge into." : detail)
                            .kauriFont(.caption)
                            .foregroundStyle(KauriColor.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    if isMerging {
                        Button("Cancel", action: onCancelMerge).buttonStyle(.kauriText)
                    }
                    KauriCloseButton(action: onClose)
                }

                if !isMerging {
                    HStack(spacing: 10) {
                        action("Rename", "pencil", action: onRename)
                        action("Merge", "arrow.triangle.merge", action: onMerge)
                            .disabled(!canMerge)
                            .opacity(canMerge ? 1 : 0.45)
                        action("Delete", "trash", tint: KauriColor.linkFading, action: onDelete)
                    }
                }
            }
        }
    }

    private func action(_ title: String, _ icon: String, tint: Color = KauriColor.ink,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 14, weight: .semibold))
                Text(title).kauriFont(.action)
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(KauriColor.surfaceSunk,
                        in: RoundedRectangle(cornerRadius: KauriMetrics.largeButtonRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: KauriMetrics.largeButtonRadius, style: .continuous)
                    .strokeBorder(KauriColor.hairlineSoft, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack(spacing: 24) {
        NodeCard(title: "Friction", detail: "Strong · 4 links · 2 questions", isMerging: false, canMerge: true,
                 onRename: {}, onMerge: {}, onCancelMerge: {}, onDelete: {}, onClose: {})
        NodeCard(title: "Frictional force", detail: "", isMerging: true, canMerge: true,
                 onRename: {}, onMerge: {}, onCancelMerge: {}, onDelete: {}, onClose: {})
    }
    .frame(width: 460)
    .padding(40)
    .background(KauriColor.background)
}
