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

    // Mastery (see MasteryEngine). stability 0 + reviewCount 0 = never practised.
    var masteryStability: Double = 0
    var lastReviewed: Date?
    var reviewCount: Int = 0
    var lapsed: Bool = false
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

    var mastery: MasteryEngine.State {
        get { .init(stability: masteryStability, lastReviewed: lastReviewed, reviews: reviewCount, lapsed: lapsed) }
        set {
            masteryStability = newValue.stability
            lastReviewed = newValue.lastReviewed
            reviewCount = newValue.reviews
            lapsed = newValue.lapsed
        }
    }

    func status(now: Date) -> MasteryEngine.Status {
        MasteryEngine.status(mastery, now: now, strictness: map?.strictness ?? .standard)
    }

    /// All links touching this node.
    var links: [MapLink] { outgoingLinks + incomingLinks }

    /// Rated questions that touched this node (saved-for-later ones don't count yet).
    var ratedQuestionCount: Int { questions.filter { !$0.isDeleted && $0.rating != nil }.count }

    /// Drives dot size, 0...1: practice (rated questions) on a log curve, with syllabus
    /// importance as a head start for preset nodes. See NodeSizing.
    var displayImportance: Double {
        NodeSizing.size(syllabusImportance: isCustom ? nil : importance, ratedQuestions: ratedQuestionCount)
    }
}
