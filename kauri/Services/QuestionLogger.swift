import Foundation
import SwiftData

/// Saves questions and turns ratings into link changes.
enum QuestionLogger {

    /// Saves (or updates) a question. With a rating, updates each node's mastery
    /// (a miss is spread across the question's concepts) and makes sure the
    /// concepts are linked.
    /// - Returns: the rated nodes (for the "pop" animation).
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
        _ = linksToUpdate(for: nodes, in: map, now: now)   // creates links for new combinations
        for node in nodes {
            node.mastery = MasteryEngine.apply(rating, to: node.mastery, now: now, conceptCount: nodes.count)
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
