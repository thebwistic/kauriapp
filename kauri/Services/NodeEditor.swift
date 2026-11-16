import Foundation
import CoreGraphics
import SwiftData

/// Hand-editing a map's dots: add, rename, move, delete.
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
}
