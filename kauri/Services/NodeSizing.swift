import CoreGraphics
import Foundation

/// Node size = how much practice is behind it. Colour says how strong it is;
/// size says how much evidence there is. So a big red node means "practised a lot,
/// still fading". Pure, unit tested; all numbers in `Config`.
enum NodeSizing {
    struct Config: Equatable {
        /// Rated questions at which practice alone reaches full size.
        var saturation = 20
        /// How much of the size a syllabus node's importance can give before any practice.
        var syllabusHeadStart = 0.6
        /// Drawn dot sizes (the tap area is always at least 44pt).
        var minDiameter: CGFloat = 16
        var maxDiameter: CGFloat = 32

        static let standard = Config()
    }

    /// 0…1. Practice follows a log curve: the first few questions show clearly,
    /// later ones barely change it, so one heavily studied topic can't swamp the map.
    /// - Parameters:
    ///   - syllabusImportance: nil for hand-made nodes (they start at the minimum).
    ///   - ratedQuestions: questions with a rating that touched this node
    ///     (saved-for-later ones don't count until rated).
    static func size(syllabusImportance: Double?, ratedQuestions: Int, config: Config = .standard) -> Double {
        let head = min(max(syllabusImportance ?? 0, 0), 1) * config.syllabusHeadStart
        let n = Double(max(0, ratedQuestions))
        let practice = min(1, log(1 + n) / log(1 + Double(max(1, config.saturation))))
        return min(1, head + (1 - head) * practice)
    }

    static func diameter(for size: Double, config: Config = .standard) -> CGFloat {
        config.minDiameter + (config.maxDiameter - config.minDiameter) * CGFloat(min(max(size, 0), 1))
    }
}
