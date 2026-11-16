import Foundation
import SwiftData

/// A concept on a map: from a syllabus, or added by hand.
@Model
final class Node {
    var title: String
    /// Normalised 0...1 position in the map's own coordinate space.
    /// Convert to points at draw time from the available size.
    var x: Double
    var y: Double
    /// Syllabus importance, 0...1. Hand-made nodes ignore it (see `displayImportance`).
    var importance: Double
    /// True for nodes the student added (not from a syllabus).
    var isCustom: Bool = false
    var map: StudyMap?

    // Inverses (needed by SwiftData so deletes clean up correctly).
    @Relationship(deleteRule: .cascade, inverse: \MapLink.from)
    var outgoingLinks: [MapLink] = []
    @Relationship(deleteRule: .cascade, inverse: \MapLink.to)
    var incomingLinks: [MapLink] = []
    @Relationship(inverse: \LoggedQuestion.nodes)
    var questions: [LoggedQuestion] = []

    init(title: String, x: Double, y: Double, importance: Double, isCustom: Bool = false) {
        self.title = title
        self.x = x
        self.y = y
        self.importance = importance
        self.isCustom = isCustom
    }

    /// All links touching this node.
    var links: [MapLink] { outgoingLinks + incomingLinks }

    /// Drives dot size, 0...1. Syllabus nodes use their set importance; hand-made
    /// nodes grow with use (links + questions), so students never set it.
    var displayImportance: Double {
        isCustom ? Node.derivedImportance(links: links.count, questions: questions.count) : importance
    }

    /// 0 with nothing attached, 1 at eight or more links + questions.
    static func derivedImportance(links: Int, questions: Int) -> Double {
        min(1, Double(max(0, links) + max(0, questions)) / 8)
    }
}
