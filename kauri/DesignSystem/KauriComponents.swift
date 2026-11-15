import SwiftUI

// MARK: - Card

/// Floating card container: surface @95%, 24pt radius, hairline border, soft shadow.
struct KauriCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(EdgeInsets(top: 16, leading: 18, bottom: 18, trailing: 18))
            .background {
                // Shadow on the shape only, so it doesn't bleed onto the card's contents.
                RoundedRectangle(cornerRadius: KauriMetrics.cardRadius, style: .continuous)
                    .fill(KauriColor.surface.opacity(0.95))
                    .kauriCardShadow()
            }
            .overlay(
                RoundedRectangle(cornerRadius: KauriMetrics.cardRadius, style: .continuous)
                    .strokeBorder(KauriColor.hairline, lineWidth: 1)
            )
    }
}

// MARK: - Button styles

/// Filled green button ("Next", "Got it").
struct KauriPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .kauriFont(.action)
            .fontWeight(.semibold)
            .foregroundStyle(KauriColor.onPrimary)
            .padding(.horizontal, 20)
            .frame(minHeight: KauriMetrics.minTap)
            .background(KauriColor.primary, in: RoundedRectangle(cornerRadius: KauriMetrics.buttonRadius, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .contentShape(Rectangle())
    }
}

/// Plain green text button ("Save for later", "Back").
struct KauriTextButtonStyle: ButtonStyle {
    var color: Color = KauriColor.primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .kauriFont(.action)
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .frame(minHeight: KauriMetrics.minTap)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Rectangle())
    }
}

/// Outlined surface button ("New map" in the sidebar).
struct KauriOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .kauriFont(.button)
            .fontWeight(.medium)
            .foregroundStyle(KauriColor.ink)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .background(KauriColor.surface, in: RoundedRectangle(cornerRadius: KauriMetrics.largeButtonRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: KauriMetrics.largeButtonRadius, style: .continuous)
                    .strokeBorder(KauriColor.hairline, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

extension ButtonStyle where Self == KauriPrimaryButtonStyle {
    static var kauriPrimary: KauriPrimaryButtonStyle { .init() }
}
extension ButtonStyle where Self == KauriTextButtonStyle {
    static var kauriText: KauriTextButtonStyle { .init() }
}
extension ButtonStyle where Self == KauriOutlineButtonStyle {
    static var kauriOutline: KauriOutlineButtonStyle { .init() }
}

// MARK: - Circle icon buttons

/// Round surface button with an SF Symbol (toolbar "?" and archive).
/// Visual size is `diameter`; tap area is never below 44pt.
struct KauriCircleButton: View {
    let systemImage: String
    let label: String
    var diameter: CGFloat = KauriMetrics.toolbarButton
    var tint: Color = KauriColor.node
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: diameter * 0.42, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: diameter, height: diameter)
                .background(KauriColor.surface, in: Circle())
                .overlay(Circle().strokeBorder(KauriColor.hairline, lineWidth: 1))
                .frame(minWidth: KauriMetrics.minTap, minHeight: KauriMetrics.minTap)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Small grey close (×) button used on floating cards.
struct KauriCloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(KauriColor.ink)
                .frame(width: 32, height: 32)
                .background(KauriColor.closeFill, in: Circle())
                .frame(width: KauriMetrics.minTap, height: KauriMetrics.minTap)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
    }
}

// MARK: - Camera

/// 80pt green capture button in a 96pt ring.
struct KauriCameraButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "camera")
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(KauriColor.onPrimary)
                .frame(width: KauriMetrics.cameraButton, height: KauriMetrics.cameraButton)
                .background(KauriColor.primary, in: Circle())
                .shadow(color: KauriColor.primary.opacity(0.3), radius: 10, x: 0, y: 8)
                .frame(width: KauriMetrics.cameraRing, height: KauriMetrics.cameraRing)
                .overlay(Circle().strokeBorder(KauriColor.nodeRing, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Capture a question")
    }
}

// MARK: - Rating

/// One of the three outcome buttons: coloured dot + label.
struct KauriRatingButton: View {
    let rating: Rating
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Circle().fill(rating.color).frame(width: 8, height: 8)
                Text(rating.title).kauriFont(.button)
            }
            .foregroundStyle(KauriColor.ink)
            .frame(maxWidth: .infinity, minHeight: KauriMetrics.ratingHeight)
            .background(KauriColor.surfaceSunk, in: RoundedRectangle(cornerRadius: KauriMetrics.ratingRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: KauriMetrics.ratingRadius, style: .continuous)
                    .strokeBorder(KauriColor.hairlineSoft, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The row of all three rating buttons.
struct KauriRatingRow: View {
    let onRate: (Rating) -> Void

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Rating.allCases, id: \.self) { rating in
                KauriRatingButton(rating: rating) { onRate(rating) }
            }
        }
    }
}

// MARK: - Node label

/// Small translucent pill behind a node's name on the map.
/// A node's name on the map. No box: a soft halo in the map's background colour
/// keeps it readable over links while the grid shows through around the letters.
struct KauriLabelPill: View {
    let text: String
    var emphasised = false

    var body: some View {
        Text(text)
            .kauriFont(emphasised ? .nodeLabelBold : .nodeLabel)
            .foregroundStyle(KauriColor.ink)
            .lineLimit(1)
            // Two stacked glows = a tight halo that fades out (cheap: text-only).
            .shadow(color: KauriColor.background, radius: 1)
            .shadow(color: KauriColor.background, radius: 3)
            .shadow(color: KauriColor.background.opacity(0.8), radius: 6)
            .padding(.vertical, 2)
            .padding(.horizontal, 4)
    }
}

// MARK: - Gallery

#if DEBUG
/// Every token and component on one screen. Launch with `-gallery` to see it in the app.
struct DesignSystemGallery: View {
  var body: some View {
    ScrollView {
        VStack(alignment: .leading, spacing: 28) {
            Text("Physics · Mechanics").kauriFont(.mapTitle)

            HStack(spacing: 10) {
                ForEach([
                    ("background", KauriColor.background), ("sidebar", KauriColor.sidebar),
                    ("surface", KauriColor.surface), ("ink", KauriColor.ink),
                    ("muted", KauriColor.muted), ("primary", KauriColor.primary),
                    ("node", KauriColor.node), ("strong", KauriColor.linkStrong),
                    ("fading", KauriColor.linkFading), ("amber", KauriColor.amber),
                ], id: \.0) { name, color in
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 10).fill(color)
                            .frame(width: 52, height: 52)
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(KauriColor.hairline))
                        Text(name).kauriFont(.caption).foregroundStyle(KauriColor.muted)
                    }
                }
            }

            HStack(spacing: 16) {
                KauriLabelPill(text: "Friction", emphasised: true)
                KauriLabelPill(text: "Inclined plane")
                KauriCircleButton(systemImage: "questionmark", label: "Show tips", diameter: 40, tint: KauriColor.muted) {}
                KauriCircleButton(systemImage: "clock.arrow.circlepath", label: "Question archive") {}
                KauriCameraButton {}
            }

            Button { } label: { Label("New map", systemImage: "plus") }
                .buttonStyle(.kauriOutline)
                .frame(width: 276)

            KauriCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("New question", systemImage: "viewfinder").kauriFont(.cardTitle)
                        Spacer()
                        Button("Save for later") {}.buttonStyle(.kauriText)
                        KauriCloseButton {}
                    }
                    HStack(alignment: .center, spacing: 16) {
                        RoundedRectangle(cornerRadius: 14).fill(KauriColor.thumbnail)
                            .frame(width: KauriMetrics.thumbnail, height: KauriMetrics.thumbnail)
                        VStack(alignment: .leading, spacing: 10) {
                            Text("A 5 kg block rests on a rough 30° incline. The coefficient of static friction is 0.4. Will the block slide?")
                                .kauriFont(.body)
                            Text("Friction, Inclined plane, Normal force · tap the map to change")
                                .kauriFont(.caption).foregroundStyle(KauriColor.muted)
                        }
                    }
                    KauriRatingRow { _ in }
                }
            }
            .frame(width: 620)

            HStack {
                Button("Back") {}.buttonStyle(.kauriText)
                Button("Skip") {}.buttonStyle(KauriTextButtonStyle(color: KauriColor.muted))
                Button("Next") {}.buttonStyle(.kauriPrimary)
            }
        }
        .foregroundStyle(KauriColor.ink)
        .padding(32)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .background(KauriColor.background.ignoresSafeArea())
  }
}

#Preview("Design system") { DesignSystemGallery() }
#endif
