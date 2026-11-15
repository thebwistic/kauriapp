import SwiftUI

/// Text styles from the mockups, in SF Pro. Sizes scale with Dynamic Type
/// (each is anchored to the nearest system text style).
enum KauriFont: CaseIterable {
    case mapTitle      // 22 semibold — toolbar map title
    case button        // 16 semibold — rating buttons, "New map"
    case body          // 15 regular — question text
    case cardTitle     // 15 semibold — "New question"
    case action        // 15 medium — "Save for later", "Back"
    case nodeLabel     // 14 medium — node label pill
    case nodeLabelBold // 15 semibold — most important / selected node label
    case caption       // 13 regular — "tap the map to change"
    case small         // 14 regular — "Skip"

    var size: CGFloat {
        switch self {
        case .mapTitle: 22
        case .button: 16
        case .body, .cardTitle, .action, .nodeLabelBold: 15
        case .nodeLabel, .small: 14
        case .caption: 13
        }
    }

    var weight: Font.Weight {
        switch self {
        case .mapTitle, .button, .cardTitle, .nodeLabelBold: .semibold
        case .action, .nodeLabel: .medium
        case .body, .caption, .small: .regular
        }
    }

    var relativeTo: Font.TextStyle {
        switch self {
        case .mapTitle: .title2
        case .button: .callout
        case .body, .cardTitle, .action, .nodeLabelBold: .subheadline
        case .nodeLabel, .small: .subheadline
        case .caption: .footnote
        }
    }
}

private struct KauriFontModifier: ViewModifier {
    let style: KauriFont
    @ScaledMetric private var size: CGFloat

    init(_ style: KauriFont) {
        self.style = style
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: style.weight))
    }
}

extension View {
    /// Apply a Kauri text style: `Text("Hi").kauriFont(.body)`
    func kauriFont(_ style: KauriFont) -> some View {
        modifier(KauriFontModifier(style))
    }
}
