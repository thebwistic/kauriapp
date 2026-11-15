import Foundation
import SwiftData

/// A question the student photographed and (optionally) rated.
@Model
final class LoggedQuestion {
    var createdAt: Date
    @Attribute(.externalStorage) var imageData: Data?
    var text: String
    /// Concepts it touched.
    var nodes: [Node] = []
    /// nil = saved for later.
    var rating: Rating?
    var map: StudyMap?

    init(createdAt: Date = .now, imageData: Data? = nil, text: String, nodes: [Node] = [], rating: Rating? = nil) {
        self.createdAt = createdAt
        self.imageData = imageData
        self.text = text
        self.nodes = nodes
        self.rating = rating
    }
}
