import Foundation

/// How a question went. Outcome-based, 3 levels (see CLAUDE.md → Product rules).
enum Rating: String, Codable, CaseIterable {
    case missed, gotThere, nailedIt
}

/// Per-map preset controlling how readily links turn green and how fast they fade.
enum Strictness: String, Codable, CaseIterable {
    case relaxed, standard, strict
}
