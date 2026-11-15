import SwiftUI

/// Map toolbar: map title on the left; "?" tips and question archive on the right.
/// Uses the system toolbar so it plays well with the sidebar toggle and multitasking.
struct MapToolbar: ViewModifier {
    let title: String
    var onTips: () -> Void = {}
    var onArchive: () -> Void = {}

    func body(content: Content) -> some View {
        content
            // No system title: the leading item draws it in the mockup's style.
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(title)
                        .kauriFont(.mapTitle)
                        .tracking(-0.2)
                        .foregroundStyle(KauriColor.ink)
                        .lineLimit(1)
                        .fixedSize()
                        .accessibilityAddTraits(.isHeader)
                }
                .plainItem()
                ToolbarItem(placement: .topBarTrailing) {
                    KauriCircleButton(systemImage: "questionmark", label: "Show tips",
                                      diameter: 40, tint: KauriColor.muted, action: onTips)
                }
                .plainItem()
                ToolbarItem(placement: .topBarTrailing) {
                    KauriCircleButton(systemImage: "clock.arrow.circlepath", label: "Question archive",
                                      action: onArchive)
                }
                .plainItem()
            }
    }
}

extension View {
    func mapToolbar(title: String, onTips: @escaping () -> Void = {}, onArchive: @escaping () -> Void = {}) -> some View {
        modifier(MapToolbar(title: title, onTips: onTips, onArchive: onArchive))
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
