import Foundation
import SwiftData

/// Built-in syllabi a map can be built from. Positions are normalised (0…1).
/// Real syllabus data comes later; these cover the maps in the mockup.
struct Syllabus: Identifiable, Hashable {
    struct Concept: Hashable {
        let title: String
        let x: Double
        let y: Double
        let importance: Double
    }

    let id: String
    let name: String
    let concepts: [Concept]
    /// Pairs of concept titles.
    let links: [[String]]
}

enum SyllabusCatalog {
    static let all: [Syllabus] = [physicsMechanics, chemistryBonding, mathsCalculus, biologyCells]

    static func syllabus(id: String?) -> Syllabus? {
        all.first { $0.id == id }
    }

    /// Replaces the map's nodes and links with the syllabus. Questions are kept,
    /// but lose their concept tags (the old nodes are gone).
    static func apply(_ syllabus: Syllabus, to map: StudyMap, in context: ModelContext,
                      strength: (String, String) -> Double = { _, _ in StrengthEngine.newLinkStrength },
                      now: Date = .now) {
        for link in map.links { context.delete(link) }
        for node in map.nodes { context.delete(node) }
        map.links = []
        map.nodes = []

        var byTitle: [String: Node] = [:]
        for c in syllabus.concepts {
            let node = Node(title: c.title, x: c.x, y: c.y, importance: c.importance)
            map.nodes.append(node)
            byTitle[c.title] = node
        }
        for pair in syllabus.links {
            guard pair.count == 2, let a = byTitle[pair[0]], let b = byTitle[pair[1]] else { continue }
            map.links.append(MapLink(from: a, to: b, strength: strength(pair[0], pair[1]), lastUpdated: now))
        }
        map.syllabusID = syllabus.id
    }

    /// Puts syllabus nodes back where the syllabus places them. Hand-made nodes
    /// (and renamed ones) stay where the student put them. Returns how many moved.
    @discardableResult
    static func resetLayout(of map: StudyMap, in context: ModelContext) -> Int {
        guard let syllabus = syllabus(id: map.syllabusID) else { return 0 }
        var moved = 0
        for node in map.nodes where !node.isCustom {
            guard let c = syllabus.concepts.first(where: { $0.title == node.title }),
                  node.x != c.x || node.y != c.y else { continue }
            node.x = c.x
            node.y = c.y
            moved += 1
        }
        try? context.save()
        return moved
    }

    // MARK: - Data

    /// Matches design/mockups/iPad-Home.dc.html (map area x 300…1194, y 0…834).
    static let physicsMechanics = Syllabus(
        id: "physics-mechanics",
        name: "Physics · Mechanics",
        concepts: [
            .init(title: "Friction",           x: 0.445, y: 0.418, importance: 1.00),
            .init(title: "Inclined plane",     x: 0.244, y: 0.251, importance: 0.43),
            .init(title: "Newton's 2nd law",   x: 0.669, y: 0.263, importance: 0.71),
            .init(title: "Normal force",       x: 0.221, y: 0.562, importance: 0.29),
            .init(title: "Free-body diagrams", x: 0.702, y: 0.526, importance: 0.43),
            .init(title: "Vectors",            x: 0.378, y: 0.658, importance: 0.29),
            .init(title: "Work & energy",      x: 0.826, y: 0.670, importance: 0.14),
            .init(title: "Circular motion",    x: 0.110, y: 0.370, importance: 0.00),
        ],
        links: [
            ["Inclined plane", "Newton's 2nd law"], ["Circular motion", "Inclined plane"],
            ["Circular motion", "Normal force"], ["Inclined plane", "Friction"],
            ["Friction", "Newton's 2nd law"], ["Normal force", "Friction"],
            ["Friction", "Free-body diagrams"], ["Newton's 2nd law", "Free-body diagrams"],
            ["Normal force", "Vectors"], ["Vectors", "Free-body diagrams"],
            ["Free-body diagrams", "Work & energy"],
        ]
    )

    static let chemistryBonding = Syllabus(
        id: "chemistry-bonding",
        name: "Chemistry · Bonding",
        concepts: [
            .init(title: "Electronegativity", x: 0.46, y: 0.40, importance: 1.00),
            .init(title: "Ionic bonds",       x: 0.24, y: 0.26, importance: 0.71),
            .init(title: "Covalent bonds",    x: 0.68, y: 0.26, importance: 0.71),
            .init(title: "Metallic bonds",    x: 0.16, y: 0.52, importance: 0.29),
            .init(title: "Polarity",          x: 0.70, y: 0.52, importance: 0.43),
            .init(title: "Lewis structures",  x: 0.84, y: 0.36, importance: 0.29),
            .init(title: "VSEPR shapes",      x: 0.82, y: 0.68, importance: 0.29),
            .init(title: "Intermolecular forces", x: 0.42, y: 0.66, importance: 0.43),
        ],
        links: [
            ["Electronegativity", "Ionic bonds"], ["Electronegativity", "Covalent bonds"],
            ["Electronegativity", "Polarity"], ["Ionic bonds", "Metallic bonds"],
            ["Covalent bonds", "Lewis structures"], ["Lewis structures", "VSEPR shapes"],
            ["VSEPR shapes", "Polarity"], ["Polarity", "Intermolecular forces"],
            ["Metallic bonds", "Intermolecular forces"],
        ]
    )

    static let mathsCalculus = Syllabus(
        id: "maths-calculus",
        name: "Mathematics · Calculus",
        concepts: [
            .init(title: "Derivatives",     x: 0.44, y: 0.36, importance: 1.00),
            .init(title: "Limits",          x: 0.18, y: 0.26, importance: 0.57),
            .init(title: "Chain rule",      x: 0.70, y: 0.24, importance: 0.57),
            .init(title: "Product rule",    x: 0.80, y: 0.44, importance: 0.29),
            .init(title: "Integration",     x: 0.40, y: 0.62, importance: 0.86),
            .init(title: "Area under curve", x: 0.16, y: 0.56, importance: 0.29),
            .init(title: "Optimisation",    x: 0.70, y: 0.66, importance: 0.43),
        ],
        links: [
            ["Limits", "Derivatives"], ["Derivatives", "Chain rule"], ["Derivatives", "Product rule"],
            ["Derivatives", "Integration"], ["Integration", "Area under curve"],
            ["Derivatives", "Optimisation"], ["Limits", "Area under curve"],
        ]
    )

    static let biologyCells = Syllabus(
        id: "biology-cells",
        name: "Biology · Cells",
        concepts: [
            .init(title: "Cell membrane",  x: 0.44, y: 0.38, importance: 1.00),
            .init(title: "Diffusion",      x: 0.20, y: 0.28, importance: 0.57),
            .init(title: "Osmosis",        x: 0.16, y: 0.52, importance: 0.57),
            .init(title: "Active transport", x: 0.42, y: 0.62, importance: 0.43),
            .init(title: "Organelles",     x: 0.70, y: 0.26, importance: 0.71),
            .init(title: "Mitochondria",   x: 0.84, y: 0.44, importance: 0.29),
            .init(title: "Cell division",  x: 0.72, y: 0.64, importance: 0.43),
        ],
        links: [
            ["Cell membrane", "Diffusion"], ["Diffusion", "Osmosis"], ["Cell membrane", "Osmosis"],
            ["Cell membrane", "Active transport"], ["Cell membrane", "Organelles"],
            ["Organelles", "Mitochondria"], ["Mitochondria", "Active transport"],
            ["Organelles", "Cell division"],
        ]
    )
}
