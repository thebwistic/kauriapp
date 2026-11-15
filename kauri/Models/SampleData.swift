import Foundation
import SwiftData

/// Seed data matching design/mockups/iPad-Home.dc.html.
/// Positions are normalised from the mockup's map area (x 300…1194, y 0…834).
enum SampleData {

    /// Builds the "Physics · Mechanics" map and inserts it into `context`.
    @discardableResult
    static func insertPhysicsMap(into context: ModelContext, now: Date = .now) -> StudyMap {
        let map = StudyMap(name: "Physics · Mechanics", createdAt: now)
        context.insert(map)

        func node(_ title: String, _ x: Double, _ y: Double, _ importance: Double) -> Node {
            let n = Node(title: title, x: x, y: y, importance: importance)
            map.nodes.append(n)
            return n
        }

        let friction   = node("Friction",           0.445, 0.418, 1.00)
        let inclined   = node("Inclined plane",     0.244, 0.251, 0.43)
        let newton     = node("Newton's 2nd law",   0.669, 0.263, 0.71)
        let normal     = node("Normal force",       0.221, 0.562, 0.29)
        let freeBody   = node("Free-body diagrams", 0.702, 0.526, 0.43)
        let vectors    = node("Vectors",            0.378, 0.658, 0.29)
        let work       = node("Work & energy",      0.826, 0.670, 0.14)
        let circular   = node("Circular motion",    0.110, 0.370, 0.00)

        // Strengths chosen to reproduce the mockup's colours and thickness
        // (green = strong, red = fading; ~0.5 is the Standard threshold).
        func link(_ a: Node, _ b: Node, _ strength: Double) {
            map.links.append(MapLink(from: a, to: b, strength: strength, lastUpdated: now))
        }

        link(inclined, newton,   0.55)
        link(circular, inclined, 0.60)
        link(circular, normal,   0.20)
        link(inclined, friction, 0.95)
        link(friction, newton,   0.85)
        link(normal,   friction, 0.30)
        link(friction, freeBody, 0.42)
        link(newton,   freeBody, 0.70)
        link(normal,   vectors,  0.25)
        link(vectors,  freeBody, 0.65)
        link(freeBody, work,     0.20)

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
