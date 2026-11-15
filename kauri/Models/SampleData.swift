import Foundation
import SwiftData

/// Seed data matching design/mockups/iPad-Home.dc.html.
enum SampleData {

    /// Strengths chosen to reproduce the mockup's colours and thickness
    /// (green = strong, red = fading; 0.5 is the Standard threshold).
    static let physicsStrengths: [String: Double] = [
        "Inclined plane|Newton's 2nd law": 0.55,
        "Circular motion|Inclined plane": 0.60,
        "Circular motion|Normal force": 0.20,
        "Inclined plane|Friction": 0.95,
        "Friction|Newton's 2nd law": 0.85,
        "Normal force|Friction": 0.30,
        "Friction|Free-body diagrams": 0.42,
        "Newton's 2nd law|Free-body diagrams": 0.70,
        "Normal force|Vectors": 0.25,
        "Vectors|Free-body diagrams": 0.65,
        "Free-body diagrams|Work & energy": 0.20,
    ]

    /// Builds the "Physics · Mechanics" map and inserts it into `context`.
    @discardableResult
    static func insertPhysicsMap(into context: ModelContext, now: Date = .now) -> StudyMap {
        let map = StudyMap(name: "Physics · Mechanics", createdAt: now)
        context.insert(map)
        SyllabusCatalog.apply(SyllabusCatalog.physicsMechanics, to: map, in: context,
                              strength: { physicsStrengths["\($0)|\($1)"] ?? StrengthEngine.newLinkStrength },
                              now: now)
        return map
    }

    /// Inserts the sample map on first launch (when the store has no maps).
    static func seedIfEmpty(_ context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<StudyMap>())) ?? 0
        guard count == 0 else { return }
        insertPhysicsMap(into: context)
        try? context.save()
    }
}

// MARK: - Previews

extension ModelContainer {
    static let schema = Schema([StudyMap.self, Node.self, MapLink.self, LoggedQuestion.self])

    /// In-memory container with the sample map, for SwiftUI previews.
    @MainActor
    static var preview: ModelContainer {
        do {
            let container = try ModelContainer(
                for: schema,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
            SampleData.insertPhysicsMap(into: container.mainContext)
            return container
        } catch {
            fatalError("Preview container failed: \(error)")
        }
    }
}
