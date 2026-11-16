import Foundation
import CoreGraphics
import SwiftData

/// Hand-editing a map's dots: add, rename, move, delete, merge.
/// Every change is saved straight away.
enum NodeEditor {

    enum AddResult {
        case created(Node)
        /// A dot with the same name already exists; nothing was created.
        case existing(Node)
        /// The name was empty.
        case invalid
    }

    /// Adds a hand-made dot. `position` nil = pick a spot (near `anchors` if given).
    @discardableResult
    static func add(title raw: String, at position: CGPoint? = nil, near anchors: [Node] = [],
                    to map: StudyMap, in context: ModelContext) -> AddResult {
        let title = ConceptMatcher.cleanTitle(raw)
        guard !title.isEmpty else { return .invalid }
        if let same = map.nodes.first(where: { ConceptMatcher.isSame($0.title, title) }) {
            return .existing(same)
        }
        let existing = map.nodes.map { CGPoint(x: $0.x, y: $0.y) }
        let spot = position.map(NodePlacer.clamp)
            ?? NodePlacer.spot(existing: existing, near: anchors.map { CGPoint(x: $0.x, y: $0.y) })
        let node = Node(title: title, x: spot.x, y: spot.y, importance: 0, isCustom: true)
        map.nodes.append(node)
        try? context.save()
        return .created(node)
    }

    enum RenameResult { case renamed, duplicate(Node), invalid }

    @discardableResult
    static func rename(_ node: Node, to raw: String, in context: ModelContext) -> RenameResult {
        let title = ConceptMatcher.cleanTitle(raw)
        guard !title.isEmpty else { return .invalid }
        if let other = node.map?.nodes.first(where: {
            $0.persistentModelID != node.persistentModelID && ConceptMatcher.isSame($0.title, title)
        }) {
            return .duplicate(other)
        }
        node.title = title
        try? context.save()
        return .renamed
    }

    static func move(_ node: Node, to position: CGPoint, in context: ModelContext) {
        let p = NodePlacer.clamp(position)
        node.x = p.x
        node.y = p.y
        try? context.save()
    }

    /// Deletes a dot and its links. Questions stay (they just lose this concept).
    static func delete(_ node: Node, in context: ModelContext) {
        for link in node.links { context.delete(link) }
        context.delete(node)
        try? context.save()
    }

    /// Folds `source` into `target`: links and questions move across, then `source`
    /// is deleted. Where both had a link to the same dot, the stronger one is kept.
    static func merge(_ source: Node, into target: Node, in context: ModelContext) {
        guard source.persistentModelID != target.persistentModelID,
              source.modelContext != nil, target.modelContext != nil else { return }
        let targetID = target.persistentModelID
        let sourceID = source.persistentModelID

        for link in source.links {
            guard let a = link.from, let b = link.to else { context.delete(link); continue }
            let other = a.persistentModelID == sourceID ? b : a
            let otherID = other.persistentModelID

            if otherID == targetID || otherID == sourceID {
                // Would become a link from the dot to itself.
                context.delete(link)
                continue
            }
            if let kept = target.links.first(where: { existing in
                existing.persistentModelID != link.persistentModelID && existing.connects(other)
            }) {
                // Both had this link: keep whichever is stronger right now.
                let now = Date()
                if link.effectiveStrength(now: now) > kept.effectiveStrength(now: now) {
                    kept.engineState = link.engineState
                }
                context.delete(link)
            } else if a.persistentModelID == sourceID {
                link.from = target
            } else {
                link.to = target
            }
        }

        for question in source.questions {
            var nodes = question.nodes.filter { $0.persistentModelID != sourceID }
            if !nodes.contains(where: { $0.persistentModelID == targetID }) { nodes.append(target) }
            question.nodes = nodes
        }

        // Save the re-pointing first, so deleting the source can't take moved links with it.
        try? context.save()
        // Only links that still really touch the source (never the moved ones).
        for link in source.links where link.connects(source) { context.delete(link) }
        context.delete(source)
        try? context.save()
    }
}
