import Foundation
import SwiftData

/// One-time move from link strengths (old model) to node mastery (new model),
/// so existing maps keep roughly the same look. Runs once per map at launch.
enum MasteryMigration {
    static let currentVersion = 1

    /// Migrates every map still on the old model. Safe to call every launch.
    static func migrateAll(in context: ModelContext, now: Date = .now) {
        let old = (try? context.fetch(FetchDescriptor<StudyMap>(predicate: #Predicate { $0.masteryVersion < 1 }))) ?? []
        guard !old.isEmpty else { return }
        for map in old { seed(map, now: now) }
        try? context.save()
    }

    /// Gives each node a mastery state from the average of its links' current strength.
    /// Nodes whose links were never practised (all still at the starting strength, and no
    /// questions) stay neutral.
    static func seed(_ map: StudyMap, now: Date = .now, config: MasteryConfig = .standard) {
        for node in map.nodes where node.reviewCount == 0 {
            let strengths = node.links.map { $0.effectiveStrength(now: now) }
            let practised = !node.questions.isEmpty
                || node.links.contains { abs($0.strength - StrengthEngine.newLinkStrength) > 0.001 }
            guard practised, !strengths.isEmpty else { continue }
            let mean = strengths.reduce(0, +) / Double(strengths.count)
            node.mastery = state(forOldStrength: mean, now: now, config: config)
        }
        map.masteryVersion = currentVersion
    }

    /// Old link strength → a node state that shows the same colour.
    static func state(forOldStrength m: Double, now: Date, config: MasteryConfig = .standard) -> MasteryEngine.State {
        let strongS = config.strongStability(.standard)
        if m >= 0.8 {
            return .init(stability: strongS * 1.5, lastReviewed: now, reviews: 3)
        }
        if m >= 0.5 {
            return .init(stability: 4, lastReviewed: now, reviews: 2)
        }
        // Red: last review far enough back that recall is just below the green line.
        let S = 3.0, targetR = config.threshold(.standard) - 0.15
        let days = 9 * S * (1 / targetR - 1)
        return .init(stability: S, lastReviewed: now.addingTimeInterval(-days * 86_400), reviews: 1)
    }
}
