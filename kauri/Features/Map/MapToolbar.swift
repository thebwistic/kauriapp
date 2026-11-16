import SwiftUI

/// Map toolbar: map title on the left; on the right four identical round buttons:
/// add a node, help, question history, map settings.
struct MapToolbar: ViewModifier {
    let title: String
    var onAddNode: () -> Void = {}
    var onTips: () -> Void = {}
    var onHistory: () -> Void = {}
    var onSettings: () -> Void = {}

    /// One size for all three (≥ 44pt tap target).
    static let buttonSize: CGFloat = 44

    func body(content: Content) -> some View {
        content
            // No system title: the leading item draws it in the mockup's style.
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(Self.shortTitle(title))
                        .kauriFont(.mapTitle)
                        .tracking(-0.2)
                        .foregroundStyle(KauriColor.ink)
                        .lineLimit(1)
                        .fixedSize()
                        .accessibilityLabel(title)
                        .accessibilityAddTraits(.isHeader)
                }
                .plainItem()
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 12) {
                        button("plus", "Add a node", onAddNode, tint: KauriColor.primary)
                        button("questionmark", "Show tips", onTips)
                        button("clock.arrow.circlepath", "Question history", onHistory)
                        button("slider.horizontal.3", "Map settings", onSettings)
                    }
                }
                .plainItem()
            }
    }

    private func button(_ icon: String, _ label: String, _ action: @escaping () -> Void,
                        tint: Color = KauriColor.node) -> some View {
        KauriCircleButton(systemImage: icon, label: label, diameter: Self.buttonSize, tint: tint, action: action)
    }

    /// Keeps very long names from pushing the buttons off screen.
    static func shortTitle(_ title: String, max: Int = 34) -> String {
        title.count <= max ? title : String(title.prefix(max - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }
}

extension View {
    func mapToolbar(title: String,
                    onAddNode: @escaping () -> Void = {},
                    onTips: @escaping () -> Void = {},
                    onHistory: @escaping () -> Void = {},
                    onSettings: @escaping () -> Void = {}) -> some View {
        modifier(MapToolbar(title: title, onAddNode: onAddNode, onTips: onTips, onHistory: onHistory, onSettings: onSettings))
    }
}

extension ToolbarContent {
    /// Our toolbar items draw their own background; stop iPadOS 26 adding a glass one behind them.
    @ToolbarContentBuilder
    fileprivate func plainItem() -> some ToolbarContent {
        if #available(iOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}
