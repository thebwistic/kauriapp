import Foundation

/// Decay + boost for link strength. Pure and deterministic (pass `now` in),
/// so it is easy to unit test. No SwiftData / SwiftUI in here.
///
/// Model (FSRS-inspired, see docs/DATA_MODEL.md):
/// - Each link has a `strength` (0…1) as of `lastUpdated`, and a `stability`
///   in days: the time until strength falls to 90% of where it was.
/// - Forgetting curve: effective = strength × 1 / (1 + t / (9 × S × k)),
///   t = days since lastUpdated, k = strictness decay factor.
///   (At t = S×k the link keeps exactly 90%.)
/// - A good result raises strength and multiplies stability, so each
///   successful review makes the next fade slower (spaced repetition).
enum StrengthEngine {

    /// A link's stored state. Kept separate from the SwiftData model.
    struct State: Equatable {
        var strength: Double
        var stability: Double   // days
        var lastUpdated: Date
    }

    static let defaultStability: Double = 2      // days, for a brand-new link
    static let minStability: Double = 0.5
    static let maxStability: Double = 365
    static let newLinkStrength: Double = 0.25    // fresh syllabus links start red

    // MARK: Strictness

    /// Multiplies stability: >1 fades slower.
    static func decayFactor(_ s: Strictness) -> Double {
        switch s {
        case .relaxed:  1.5
        case .standard: 1.0
        case .strict:   0.7
        }
    }

    /// Effective strength at or above this is green.
    static func greenThreshold(_ s: Strictness) -> Double {
        switch s {
        case .relaxed:  0.4
        case .standard: 0.5
        case .strict:   0.6
        }
    }

    // MARK: Decay

    static func effectiveStrength(_ state: State, now: Date, strictness: Strictness = .standard) -> Double {
        let days = max(0, now.timeIntervalSince(state.lastUpdated) / 86_400)
        let s = max(state.stability, minStability) * decayFactor(strictness)
        let retention = 1 / (1 + days / (9 * s))
        return clamp(state.strength * retention)
    }

    static func isStrong(_ state: State, now: Date, strictness: Strictness = .standard) -> Bool {
        effectiveStrength(state, now: now, strictness: strictness) >= greenThreshold(strictness)
    }

    // MARK: Boost

    /// New state after a rating. Decay up to `now` is applied first.
    static func apply(_ rating: Rating, to state: State, now: Date, strictness: Strictness = .standard) -> State {
        let current = effectiveStrength(state, now: now, strictness: strictness)
        let threshold = greenThreshold(strictness)
        var strength: Double
        var stability = max(state.stability, minStability)

        switch rating {
        case .missed:
            // Big drop, and always red afterwards.
            strength = min(current * 0.5, threshold * 0.6)
            stability *= 0.5
        case .gotThere:
            strength = current + (1 - current) * 0.25
            stability *= 1.3
        case .nailedIt:
            strength = current + (1 - current) * 0.5
            stability *= 2.0
        }

        return State(
            strength: clamp(strength),
            stability: min(max(stability, minStability), maxStability),
            lastUpdated: now
        )
    }

    // MARK: Readiness

    /// A node's readiness: mean effective strength of its links (0 with none).
    static func readiness(of links: [State], now: Date, strictness: Strictness = .standard) -> Double {
        guard !links.isEmpty else { return 0 }
        let total = links.reduce(0) { $0 + effectiveStrength($1, now: now, strictness: strictness) }
        return total / Double(links.count)
    }

    private static func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
}
