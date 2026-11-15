import SwiftUI

/// Colour tokens from design/README.md. Light only for now (the design has no dark palette).
enum KauriColor {
    static let background   = Color(hex: 0xF7F4EC) // map canvas
    static let dotGrid      = Color(hex: 0xE1DBCB) // canvas dots
    static let sidebar      = Color(hex: 0xEDE9DD)
    static let surface      = Color(hex: 0xFFFDF8) // cards, buttons
    static let surfaceSunk  = Color(hex: 0xF6F2E9) // rating buttons
    static let closeFill    = Color(hex: 0xF1EDE2) // close button
    static let thumbnail    = Color(hex: 0xEFEADD) // photo placeholder
    static let hairline     = Color(hex: 0xDDD7C7)
    static let hairlineSoft = Color(hex: 0xE3DDCE)
    static let nodeRing     = Color(hex: 0xCFC8B5) // node outline, camera ring
    static let ink          = Color(hex: 0x1B2620) // primary text
    static let muted        = Color(hex: 0x5C625A) // secondary text
    static let primary      = Color(hex: 0x2F5D46) // buttons, camera
    static let onPrimary    = Color(hex: 0xF7F4EC) // text/icon on primary
    static let node         = Color(hex: 0x1F3A2D) // concept nodes
    static let linkStrong   = Color(hex: 0x2F8F5B) // strong links, "Nailed it"
    static let linkFading   = Color(hex: 0xCF5B43) // fading links, "Missed it"
    static let amber        = Color(hex: 0xD9A441) // selection rings, "Got there"
    static let selectedRow  = Color(hex: 0x2F5D46).opacity(0.13) // sidebar selection
    static let labelPill    = Color(hex: 0xF7F4EC).opacity(0.88) // node label backing
    static let shadow       = Color(hex: 0x1B2620) // base for shadows
}

extension Rating {
    var title: String {
        switch self {
        case .missed:   "Missed it"
        case .gotThere: "Got there"
        case .nailedIt: "Nailed it"
        }
    }

    var color: Color {
        switch self {
        case .missed:   KauriColor.linkFading
        case .gotThere: KauriColor.amber
        case .nailedIt: KauriColor.linkStrong
        }
    }
}

extension Color {
    /// `Color(hex: 0xRRGGBB)`
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red:   Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue:  Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
