import Foundation

/// Every tuning number for node mastery, in one place.
struct MasteryConfig: Equatable {
    // Stability (days until recall falls to 90%) after a node's first review.
    var firstStabilityNailed = 3.0
    var firstStabilityGotThere = 2.0
    var firstStabilityMissed = 1.0

    // Spacing-aware growth on success: S' = S × (1 + gain × spacing),
    // spacing = (1 − R) / (1 − 0.9), capped. Reviewing when R ≈ 1 (cramming)
    // adds ~nothing; reviewing as it starts to fade adds the most.
    var gainNailed = 0.8
    var gainGotThere = 0.4
    var spacingCap = 3.0

    // Missed it: S × (1 − lapsePenalty × 1/√concepts). The node is "lapsed" (red)
    // until its next success.
    var lapsePenalty = 0.4

    var minStability = 1.0
    var maxStability = 365.0

    // Per strictness: green needs R ≥ threshold; strong also needs S ≥ strongStability.
    // decay > 1 fades slower.
    var thresholds: [Strictness: Double] = [.relaxed: 0.70, .standard: 0.80, .strict: 0.85]
    var strongStabilities: [Strictness: Double] = [.relaxed: 7, .standard: 10, .strict: 14]
    var decay: [Strictness: Double] = [.relaxed: 1.5, .standard: 1.0, .strict: 0.75]

    func threshold(_ s: Strictness) -> Double { thresholds[s] ?? 0.8 }
    func strongStability(_ s: Strictness) -> Double { strongStabilities[s] ?? 10 }
    func decayFactor(_ s: Strictness) -> Double { decay[s] ?? 1 }

    static let standard = MasteryConfig()
}

/// How well each node is known. Pure and deterministic (pass `now` in), so it's
/// unit tested. Links don't store mastery: a link shows its *weaker* node.
enum MasteryEngine {

    struct State: Equatable {
        /// Days until recall falls to 90%. 0 = never reviewed.
        var stability: Double = 0
        var lastReviewed: Date?
        var reviews: Int = 0
        /// Red after Missed it, until the next success.
        var lapsed = false
    }

    /// Worst to best (link colour uses the lower of its two nodes).
    enum Status: Int, Comparable {
        case lapsed = 0, fading, neutral, weak, strong
        static func < (a: Status, b: Status) -> Bool { a.rawValue < b.rawValue }
        var isGreen: Bool { self == .weak || self == .strong }
        var label: String {
            switch self {
            case .lapsed: "Missed last time"
            case .fading: "Fading"
            case .neutral: "Not practised yet"
            case .weak: "Getting there"
            case .strong: "Strong"
            }
        }
    }

    // MARK: Recall

    /// Chance of recall now, 0…1 (1 if never reviewed: nothing to forget).
    static func retrievability(_ s: State, now: Date, strictness: Strictness = .standard,
                               config: MasteryConfig = .standard) -> Double {
        guard let last = s.lastReviewed, s.reviews > 0 else { return 1 }
        let days = max(0, now.timeIntervalSince(last) / 86_400)
        let S = max(s.stability, config.minStability) * config.decayFactor(strictness)
        return 1 / (1 + days / (9 * S))
    }

    static func status(_ s: State, now: Date, strictness: Strictness = .standard,
                       config: MasteryConfig = .standard) -> Status {
        guard s.reviews > 0 else { return .neutral }
        if s.lapsed { return .lapsed }
        let r = retrievability(s, now: now, strictness: strictness, config: config)
        guard r >= config.threshold(strictness) else { return .fading }
        return s.stability >= config.strongStability(strictness) ? .strong : .weak
    }

    /// A link's status: neutral if either end has never been practised;
    /// otherwise the weaker of its two nodes.
    static func linkStatus(_ a: State, _ b: State, now: Date, strictness: Strictness = .standard,
                           config: MasteryConfig = .standard) -> Status {
        let sa = status(a, now: now, strictness: strictness, config: config)
        let sb = status(b, now: now, strictness: strictness, config: config)
        if sa == .neutral || sb == .neutral { return .neutral }
        return min(sa, sb)
    }

    // MARK: Reviews

    /// New state after a rating. `conceptCount` = nodes in the question (spreads a miss).
    static func apply(_ rating: Rating, to s: State, now: Date, conceptCount: Int = 1,
                      config: MasteryConfig = .standard) -> State {
        var next = s
        if s.reviews == 0 {
            next.stability = switch rating {
            case .nailedIt: config.firstStabilityNailed
            case .gotThere: config.firstStabilityGotThere
            case .missed: config.firstStabilityMissed
            }
        } else {
            switch rating {
            case .nailedIt, .gotThere:
                let r = retrievability(s, now: now, config: config)   // spacing uses the base curve
                let spacing = min(config.spacingCap, max(0, (1 - r) / 0.1))
                let gain = rating == .nailedIt ? config.gainNailed : config.gainGotThere
                next.stability = s.stability * (1 + gain * spacing)
            case .missed:
                let spread = 1 / Double(max(1, conceptCount)).squareRoot()
                next.stability = s.stability * (1 - config.lapsePenalty * spread)
            }
        }
        next.stability = min(max(next.stability, config.minStability), config.maxStability)
        next.lapsed = (rating == .missed)
        next.reviews = s.reviews + 1
        next.lastReviewed = now
        return next
    }

    /// Debug: pretend `days` have passed (moves the last review back). Neutral stays neutral.
    static func aged(_ s: State, by days: Double) -> State {
        guard let last = s.lastReviewed else { return s }
        var next = s
        next.lastReviewed = last.addingTimeInterval(-days * 86_400)
        return next
    }
}
