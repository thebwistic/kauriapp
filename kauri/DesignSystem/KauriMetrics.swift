import SwiftUI

/// Spacing, radii and sizes from design/README.md and the mockups.
enum KauriMetrics {
    // Corner radii
    static let cardRadius: CGFloat = 24
    static let ratingRadius: CGFloat = 16
    static let buttonRadius: CGFloat = 12
    static let largeButtonRadius: CGFloat = 14
    static let pillRadius: CGFloat = 10

    // Spacing
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let mapEdge: CGFloat = 28   // toolbar inset from map edges

    // Sizes
    static let minTap: CGFloat = 44
    static let cameraButton: CGFloat = 80
    static let cameraRing: CGFloat = 96
    static let toolbarButton: CGFloat = 48
    static let thumbnail: CGFloat = 96
    static let ratingHeight: CGFloat = 68
    static let floatingCardMaxWidth: CGFloat = 620

    /// Floating card width: `min(620, available - 48)`.
    static func floatingCardWidth(available: CGFloat) -> CGFloat {
        max(0, min(floatingCardMaxWidth, available - 48))
    }
}

extension View {
    /// Card shadow: 0 20 50 rgba(27,38,32,.2).
    func kauriCardShadow() -> some View {
        shadow(color: KauriColor.shadow.opacity(0.2), radius: 25, x: 0, y: 20)
    }
}
