import Foundation
import SwiftData

/// One map of syllabus concepts (e.g. "Physics · Mechanics").
@Model
final class StudyMap {
    var name: String
    var createdAt: Date
    var strictness: Strictness
    var aiSuggestionsOn: Bool = true
    var isArchived: Bool = false
    /// Which built-in syllabus the nodes came from (see SyllabusCatalog). nil = none yet.
    var syllabusID: String?

    @Relationship(deleteRule: .cascade, inverse: \Node.map)
    var nodes: [Node] = []

    @Relationship(deleteRule: .cascade, inverse: \MapLink.map)
    var links: [MapLink] = []

    @Relationship(deleteRule: .cascade, inverse: \LoggedQuestion.map)
    var questions: [LoggedQuestion] = []

    init(name: String, createdAt: Date = .now, strictness: Strictness = .standard) {
        self.name = name
        self.createdAt = createdAt
        self.strictness = strictness
    }
}

extension Strictness {
    var title: String {
        switch self {
        case .relaxed:  "Relaxed"
        case .standard: "Standard"
        case .strict:   "Strict"
        }
    }
}
