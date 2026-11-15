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
    var lastUpdated: Date
    var map: StudyMap?

    init(from: Node, to: Node, strength: Double, lastUpdated: Date = .now) {
        self.from = from
        self.to = to
        self.strength = strength
        self.lastUpdated = lastUpdated
    }
}
