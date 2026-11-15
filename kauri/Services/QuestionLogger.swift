import Foundation
import SwiftData

/// Saves questions and turns ratings into link changes.
enum QuestionLogger {

    /// Saves (or updates) a question. With a rating, also updates the map's links.
    /// - Returns: the nodes whose links changed (for the "pop" animation).
    @discardableResult
    static func save(
        existing: LoggedQuestion?,
        imageData: Data?,
        text: String,
        nodes: [Node],
        rating: Rating?,
        map: StudyMap,
        context: ModelContext,
        now: Date = .now
    ) -> [Node] {
        let question: LoggedQuestion
        if let existing {
            question = existing
        } else {
            question = LoggedQuestion(createdAt: now, imageData: imageData, text: text)
            context.insert(question)
            map.questions.append(question)
        }
        question.text = text
        question.nodes = nodes
        question.rating = rating

        guard let rating else { return [] }
        let links = linksToUpdate(for: nodes, in: map, now: now)
        for link in links {
            link.engineState = StrengthEngine.apply(rating, to: link.engineState, now: now, strictness: map.strictness)
        }
        return nodes
    }

    /// Which links a question about `nodes` affects:
    /// - links between two of the question's concepts;
    /// - if there are none, the concepts get linked (each to its nearest other concept);
    /// - a single concept affects all of its links.
    static func linksToUpdate(for nodes: [Node], in map: StudyMap, now: Date) -> [MapLink] {
        let ids = Set(nodes.map(\.persistentModelID))
        guard !ids.isEmpty else { return [] }

        if ids.count == 1, let node = nodes.first {
            return map.links.filter { $0.connects(node) }
        }

        let between = map.links.filter {
            guard let a = $0.from?.persistentModelID, let b = $0.to?.persistentModelID else { return false }
            return ids.contains(a) && ids.contains(b)
        }
        if !between.isEmpty { return between }

        // New combination: link each concept to its nearest earlier one.
        var created: [MapLink] = []
        for (i, node) in nodes.enumerated() where i > 0 {
            let nearest = nodes[..<i].min { distance($0, node) < distance($1, node) }!
            let link = MapLink(from: nearest, to: node, strength: StrengthEngine.newLinkStrength, lastUpdated: now)
            map.links.append(link)
            created.append(link)
        }
        return created
    }

    private static func distance(_ a: Node, _ b: Node) -> Double {
        let dx = a.x - b.x, dy = a.y - b.y
        return dx * dx + dy * dy
    }
}
