import SwiftUI

/// The 5-step info-card walkthrough: a small card whose notch points at what it's
/// talking about, plus a soft amber ring on that spot. Nothing is blurred or boxed
/// (the mockup's blur + spotlight looked heavy; the map stays clean and fully visible).
struct TipsOverlay: View {
    /// On-screen bounds of each target, in this view's coordinate space.
    let targets: [TipTarget: CGRect]
    /// The part of the screen not covered by the sidebar or bars; the card stays in here.
    let visible: CGRect
    let onDone: () -> Void

    @State private var step = 1
    @State private var cardSize = CGSize(width: 354, height: 283)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    struct Step {
        let title: String
        let body: String
        let target: TipTarget?
        let side: Side
    }

    /// `.auto` = whichever side faces away from the middle of the map (covers least).
    enum Side { case center, right, below, above, left, auto }

    static let steps: [Step] = [
        .init(title: "This is your map.", body: "Nodes are things you know.", target: .map, side: .center),
        .init(title: "Green = strong.", body: "You've got this.", target: .strongLink, side: .auto),
        .init(title: "Red = fading.", body: "Go revisit.", target: .fadingLink, side: .auto),
        .init(title: "Snap a question.", body: "We find the nodes.", target: .camera, side: .above),
        .init(title: "Rate it. Done.", body: "Three taps.", target: nil, side: .center),
    ]

    var body: some View {
        GeometryReader { proxy in
            let bounds = CGRect(origin: .zero, size: proxy.size)
            let room = visible.intersection(bounds).isNull ? bounds : visible.intersection(bounds)
            let current = Self.steps[step - 1]
            let target = current.target.flatMap { targets[$0] }
            // The ring marks the exact spot: a link's midpoint, or the camera button.
            let ring: CGRect? = (current.target == .map) ? nil : target.map(Self.ringRect)
            let placement = Self.place(card: cardSize, near: ring, preferred: current.side, in: room)

            ZStack(alignment: .topLeading) {
                if let ring {
                    TipPing()
                        .frame(width: ring.width, height: ring.height)
                        .position(x: ring.midX, y: ring.midY)
                        .animation(reduceMotion ? nil : .smooth(duration: 0.4), value: ring)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }

                TipCard(
                    step: step,
                    content: current,
                    notch: placement.notch,
                    onBack: { go(step - 1) },
                    onSkip: onDone,
                    onNext: { step == Self.steps.count ? onDone() : go(step + 1) }
                )
                .frame(width: min(354, room.width - 32))
                .onGeometryChange(for: CGSize.self) { $0.size } action: { cardSize = $0 }
                .offset(x: placement.origin.x, y: placement.origin.y)
                .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.1), value: step)
                // Follows its target smoothly if the layout changes (e.g. sidebar opens).
                .animation(reduceMotion ? nil : .smooth(duration: 0.4), value: placement.origin)
            }
        }
        .ignoresSafeArea()
        .transition(.opacity)
    }

    private func go(_ n: Int) {
        step = min(max(n, 1), Self.steps.count)
    }

    /// A ring a little bigger than the target (never tiny).
    static func ringRect(for target: CGRect) -> CGRect {
        let side = max(36, max(target.width, target.height) + 14)
        return CGRect(x: target.midX - side / 2, y: target.midY - side / 2, width: side, height: side)
    }

    // MARK: Placement

    struct Placement {
        var origin: CGPoint
        var notch: Notch?
    }

    struct Notch {
        enum Edge { case leading, trailing, top, bottom }
        var edge: Edge
        /// Distance along that edge from the card's top/leading corner.
        var position: CGFloat
    }

    /// Puts the card next to the target on the preferred side, falling back to
    /// whichever side fits, or the centre. Always keeps it on screen.
    static func place(card: CGSize, near target: CGRect?, preferred: Side, in bounds: CGRect,
                      order explicitOrder: [Side]? = nil) -> Placement {
        let margin: CGFloat = 16, gap: CGFloat = 14
        let area = bounds.insetBy(dx: margin, dy: margin)
        func clampX(_ x: CGFloat) -> CGFloat { min(max(x, area.minX), max(area.minX, area.maxX - card.width)) }
        func clampY(_ y: CGFloat) -> CGFloat { min(max(y, area.minY), max(area.minY, area.maxY - card.height)) }
        let centre = Placement(origin: CGPoint(x: clampX(bounds.midX - card.width / 2),
                                               y: clampY(bounds.midY - card.height / 2)), notch: nil)
        guard let t = target, preferred != .center else { return centre }

        let order: [Side]
        if let explicitOrder {
            order = explicitOrder
        } else if preferred == .auto {
            let vertical: [Side] = t.midY < bounds.midY ? [.above, .below] : [.below, .above]
            let horizontal: [Side] = t.midX < bounds.midX ? [.left, .right] : [.right, .left]
            order = [vertical[0], horizontal[0], vertical[1], horizontal[1]]
        } else {
            order = [preferred] + [Side.right, .below, .above, .left].filter { $0 != preferred }
        }
        for side in order {
            switch side {
            case .right where t.maxX + gap + card.width <= area.maxX:
                let y = clampY(t.midY - card.height / 2)
                return Placement(origin: CGPoint(x: t.maxX + gap, y: y),
                                 notch: Notch(edge: .leading, position: notchPos(t.midY - y, card.height)))
            case .left where t.minX - gap - card.width >= area.minX:
                let y = clampY(t.midY - card.height / 2)
                return Placement(origin: CGPoint(x: t.minX - gap - card.width, y: y),
                                 notch: Notch(edge: .trailing, position: notchPos(t.midY - y, card.height)))
            case .below where t.maxY + gap + card.height <= area.maxY:
                let x = clampX(t.midX - card.width / 2)
                return Placement(origin: CGPoint(x: x, y: t.maxY + gap),
                                 notch: Notch(edge: .top, position: notchPos(t.midX - x, card.width)))
            case .above where t.minY - gap - card.height >= area.minY:
                let x = clampX(t.midX - card.width / 2)
                return Placement(origin: CGPoint(x: x, y: t.minY - gap - card.height),
                                 notch: Notch(edge: .bottom, position: notchPos(t.midX - x, card.width)))
            default:
                continue
            }
        }
        return centre
    }

    private static func notchPos(_ p: CGFloat, _ length: CGFloat) -> CGFloat {
        min(max(p, 32), length - 32)
    }
}

/// Soft amber ring that gently pulses on the thing a card is pointing at
/// (the same amber the app uses for selected dots).
private struct TipPing: View {
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .fill(KauriColor.amber.opacity(0.18))
            .overlay(Circle().strokeBorder(KauriColor.amber, lineWidth: 2))
            .scaleEffect(pulse ? 1.12 : 0.94)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
            }
    }
}

// MARK: - Card

private struct TipCard: View {
    let step: Int
    let content: TipsOverlay.Step
    let notch: TipsOverlay.Notch?
    let onBack: () -> Void
    let onSkip: () -> Void
    let onNext: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TipIllustration(step: step)
                .frame(height: 120)
                .frame(maxWidth: .infinity)
                .id(step)
                .transition(.opacity)

            Text(content.title)
                .font(.system(.title2, weight: .bold))
                .tracking(-0.4)
                .foregroundStyle(KauriColor.ink)
                .padding(.top, 14)
            Text(content.body)
                .kauriFont(.body)
                .foregroundStyle(KauriColor.muted)
                .padding(.top, 2)

            footer.padding(.top, 18)
        }
        .padding(24)
        .background {
            RoundedRectangle(cornerRadius: KauriMetrics.cardRadius, style: .continuous)
                .fill(KauriColor.surface)
                .kauriCardShadow()
        }
        .overlay(
            RoundedRectangle(cornerRadius: KauriMetrics.cardRadius, style: .continuous)
                .strokeBorder(KauriColor.hairline, lineWidth: 1)
        )
        .overlay { notchView }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tip \(step) of \(TipsOverlay.steps.count)")
    }

    private var footer: some View {
        HStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(1...TipsOverlay.steps.count, id: \.self) { n in
                    Capsule()
                        .fill(n == step ? KauriColor.primary : Color(hex: 0xD6D0BF))
                        .frame(width: n == step ? 20 : 6, height: 6)
                }
            }
            .accessibilityHidden(true)
            Spacer(minLength: 8)
            if step > 1 {
                Button("Back", action: onBack).buttonStyle(.kauriText)
            }
            if step < TipsOverlay.steps.count {
                Button("Skip", action: onSkip).buttonStyle(KauriTextButtonStyle(color: KauriColor.muted))
            }
            Button(step == TipsOverlay.steps.count ? "Got it" : "Next", action: onNext)
                .buttonStyle(.kauriPrimary)
        }
    }

    private var notchView: some View { CardNotch(notch: notch) }
}

/// Small rotated square on a card's edge, pointing at what the card is about.
/// Shared by the tip cards and the node card.
struct CardNotch: View {
    let notch: TipsOverlay.Notch?
    var fill: Color = KauriColor.surface

    var body: some View {
        if let notch {
            GeometryReader { proxy in
                let size: CGFloat = 16
                let p: CGPoint = {
                    switch notch.edge {
                    case .leading:  CGPoint(x: 0, y: notch.position)
                    case .trailing: CGPoint(x: proxy.size.width, y: notch.position)
                    case .top:      CGPoint(x: notch.position, y: 0)
                    case .bottom:   CGPoint(x: notch.position, y: proxy.size.height)
                    }
                }()
                Rectangle()
                    .fill(fill)
                    .frame(width: size, height: size)
                    .overlay(alignment: .center) {
                        NotchBorder(edge: notch.edge)
                            .stroke(KauriColor.hairline, lineWidth: 1)
                    }
                    .rotationEffect(.degrees(45))
                    .position(p)
            }
            .allowsHitTesting(false)
        }
    }
}

/// The two outer sides of the rotated notch square (the part outside the card).
private struct NotchBorder: Shape {
    let edge: TipsOverlay.Notch.Edge
    func path(in r: CGRect) -> Path {
        var p = Path()
        // Before the 45° rotation: leading → left+bottom, top → left+top,
        // trailing → right+top, bottom → right+bottom.
        switch edge {
        case .leading:
            p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        case .top:
            p.move(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        case .trailing:
            p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        case .bottom:
            p.move(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        }
        return p
    }
}

// MARK: - Illustrations

/// Tiny animated scenes at the top of each card.
private struct TipIllustration: View {
    let step: Int
    @State private var animate = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            MiniGrid()
            switch step {
            case 1: mapScene
            case 2: linkScene(fading: false)
            case 3: linkScene(fading: true)
            case 4: ringsScene
            default: ratingScene
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { animate = true }
        }
    }

    private func dot(_ d: CGFloat, _ x: CGFloat, _ y: CGFloat) -> some View {
        Circle().fill(KauriColor.node)
            .overlay(Circle().strokeBorder(KauriColor.surface, lineWidth: 2.5))
            .background(Circle().inset(by: -1).fill(KauriColor.nodeRing))
            .frame(width: d, height: d)
            .position(x: x, y: y)
    }

    private var mapScene: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let pts = [CGPoint(x: w * 0.2, y: h * 0.62), CGPoint(x: w * 0.45, y: h * 0.3),
                       CGPoint(x: w * 0.7, y: h * 0.66), CGPoint(x: w * 0.86, y: h * 0.3)]
            Path { p in p.addLines(pts) }
                .stroke(KauriColor.nodeRing, lineWidth: 2)
                .opacity(animate ? 1 : 0.4)
            ForEach(0..<pts.count, id: \.self) { i in
                dot([14, 18, 16, 12][i], pts[i].x, pts[i].y)
                    .scaleEffect(animate && i % 2 == 0 ? 1.12 : 1)
            }
        }
    }

    private func linkScene(fading: Bool) -> some View {
        GeometryReader { g in
            let y = g.size.height / 2, a = g.size.width * 0.3, b = g.size.width * 0.7
            Capsule()
                .fill(fading && animate ? KauriColor.linkFading : KauriColor.linkStrong)
                .frame(width: b - a, height: fading && animate ? 3 : 6)
                .opacity(fading ? 1 : (animate ? 1 : 0.55))
                .position(x: (a + b) / 2, y: y)
            dot(22, a, y)
            dot(22, b, y)
        }
    }

    private var ringsScene: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let pts = [CGPoint(x: w * 0.22, y: h * 0.35), CGPoint(x: w * 0.62, y: h * 0.36), CGPoint(x: w * 0.6, y: h * 0.72)]
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(KauriColor.amber.opacity(0.2))
                    .overlay(Circle().strokeBorder(KauriColor.amber, lineWidth: 2))
                    .frame(width: 40, height: 40)
                    .scaleEffect(animate ? 1.08 : 0.92)
                    .position(pts[i])
                dot(16, pts[i].x, pts[i].y)
            }
        }
    }

    private var ratingScene: some View {
        HStack(spacing: 10) {
            ForEach(Rating.allCases, id: \.self) { r in
                VStack(spacing: 6) {
                    Circle().fill(r.color).frame(width: 8, height: 8)
                    Text(r.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(KauriColor.ink)
                }
                .frame(width: 86, height: 60)
                .background(KauriColor.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(KauriColor.hairlineSoft))
                .scaleEffect(r == .nailedIt && animate ? 0.94 : 1)
            }
        }
    }
}

private struct MiniGrid: View {
    var body: some View {
        Canvas { context, size in
            var x: CGFloat = 10
            while x < size.width {
                var y: CGFloat = 10
                while y < size.height {
                    context.fill(Path(ellipseIn: CGRect(x: x - 1, y: y - 1, width: 2, height: 2)),
                                 with: .color(KauriColor.dotGrid))
                    y += 20
                }
                x += 20
            }
        }
        .background(KauriColor.surfaceSunk)
    }
}

#Preview {
    TipsOverlay(targets: [.strongLink: CGRect(x: 300, y: 200, width: 260, height: 180),
                          .camera: CGRect(x: 500, y: 900, width: 96, height: 96)],
                visible: CGRect(x: 0, y: 60, width: 1000, height: 1000)) {}
        .background(KauriColor.background)
}
