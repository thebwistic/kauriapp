import Foundation
import SwiftData

/// A relationship between two concepts. Named `MapLink` (not `Link`) to avoid
/// clashing with SwiftUI's `Link` view.
@Model
final class MapLink {
    var from: Node?
    var to: Node?
    /// Strength 0...1 as of `lastUpdated`.
    /// Effective strength now = StrengthEngine decay(strength, since: lastUpdated).
    var strength: Double
    /// Days until strength falls to 90%. Grows with each good result.
    var stability: Double = StrengthEngine.defaultStability
    var lastUpdated: Date
    var map: StudyMap?

    init(from: Node, to: Node, strength: Double,
         stability: Double = StrengthEngine.defaultStability, lastUpdated: Date = .now) {
        self.from = from
        self.to = to
        self.strength = strength
        self.stability = stability
        self.lastUpdated = lastUpdated
    }
}

// MARK: - StrengthEngine bridge

extension MapLink {
    var engineState: StrengthEngine.State {
        get { .init(strength: strength, stability: stability, lastUpdated: lastUpdated) }
        set {
            strength = newValue.strength
            stability = newValue.stability
            lastUpdated = newValue.lastUpdated
        }
    }

    func effectiveStrength(now: Date) -> Double {
        StrengthEngine.effectiveStrength(engineState, now: now, strictness: map?.strictness ?? .standard)
    }

    func connects(_ node: Node) -> Bool {
        from?.persistentModelID == node.persistentModelID || to?.persistentModelID == node.persistentModelID
    }
}

extension Node {
    /// Mean effective strength of this node's links (0 with none).
    func readiness(now: Date) -> Double {
        StrengthEngine.readiness(of: links.map(\.engineState), now: now,
                                 strictness: map?.strictness ?? .standard)
    }
}
