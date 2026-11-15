import Foundation
import SwiftData

/// A syllabus concept on a map.
@Model
final class Node {
    var title: String
    /// Normalised 0...1 position in the map's own coordinate space.
    /// Convert to points at draw time from the available size.
    var x: Double
    var y: Double
    /// Drives dot size, 0...1.
    var importance: Double
    var map: StudyMap?

    // Inverses (needed by SwiftData so deletes clean up correctly).
    @Relationship(deleteRule: .cascade, inverse: \MapLink.from)
    var outgoingLinks: [MapLink] = []
    @Relationship(deleteRule: .cascade, inverse: \MapLink.to)
    var incomingLinks: [MapLink] = []
    @Relationship(inverse: \LoggedQuestion.nodes)
    var questions: [LoggedQuestion] = []

    init(title: String, x: Double, y: Double, importance: Double) {
        self.title = title
        self.x = x
        self.y = y
        self.importance = importance
    }

    /// All links touching this node.
    var links: [MapLink] { outgoingLinks + incomingLinks }
}
