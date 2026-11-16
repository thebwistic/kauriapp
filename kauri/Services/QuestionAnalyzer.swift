import Foundation
import SwiftUI

/// What the AI makes of a photographed question.
struct QuestionAnalysis: Equatable {
    /// The question, digitised.
    var text: String
    /// Concept titles it touched (must match node titles on the map).
    var conceptTitles: [String]
}

/// Photo → question text + suggested concepts.
/// The real model plugs in here later; for now `MockQuestionAnalyzer` is used.
protocol QuestionAnalyzer: Sendable {
    /// - Parameters:
    ///   - imageData: JPEG of the question.
    ///   - concepts: the map's concept titles, most important first.
    ///   - suggestConcepts: false when the map's "AI suggestions" setting is off.
    func analyze(imageData: Data, concepts: [String], suggestConcepts: Bool) async throws -> QuestionAnalysis
}

/// Hard-coded stand-in: picks a canned question that fits the map's concepts.
struct MockQuestionAnalyzer: QuestionAnalyzer {
    var delay: Duration = .milliseconds(700)

    static let canned: [QuestionAnalysis] = [
        .init(text: "A 5 kg block rests on a rough 30° incline. The coefficient of static friction is 0.4. Will the block slide?",
              conceptTitles: ["Friction", "Inclined plane", "Normal force"]),
        .init(text: "A 1200 kg car rounds a bend of radius 50 m at 15 m/s. What friction force keeps it on the road?",
              conceptTitles: ["Circular motion", "Friction"]),
        .init(text: "Draw the forces on a box pushed across a floor and find its acceleration.",
              conceptTitles: ["Free-body diagrams", "Newton's 2nd law"]),
        .init(text: "Explain why sodium chloride has a high melting point.",
              conceptTitles: ["Ionic bonds", "Electronegativity"]),
        .init(text: "Predict the shape and polarity of a water molecule.",
              conceptTitles: ["VSEPR shapes", "Polarity", "Lewis structures"]),
        .init(text: "Differentiate y = (3x² + 1)⁵.",
              conceptTitles: ["Chain rule", "Derivatives"]),
        .init(text: "Find the area between y = x² and the x-axis from 0 to 3.",
              conceptTitles: ["Integration", "Area under curve"]),
        .init(text: "Why does a red blood cell burst in pure water?",
              conceptTitles: ["Osmosis", "Cell membrane"]),
    ]

    func analyze(imageData: Data, concepts: [String], suggestConcepts: Bool) async throws -> QuestionAnalysis {
        try await Task.sleep(for: delay)
        let available = Set(concepts)
        let fits = Self.canned.filter { $0.conceptTitles.allSatisfy(available.contains) }
        // Nothing canned fits (e.g. a hand-made map): no guesses, the student picks.
        var result = fits.randomElement()
            ?? QuestionAnalysis(text: "Question from your photo.", conceptTitles: [])
        if !suggestConcepts { result.conceptTitles = [] }
        return result
    }
}

// MARK: - Environment

private struct QuestionAnalyzerKey: EnvironmentKey {
    static let defaultValue: any QuestionAnalyzer = MockQuestionAnalyzer()
}

extension EnvironmentValues {
    var questionAnalyzer: any QuestionAnalyzer {
        get { self[QuestionAnalyzerKey.self] }
        set { self[QuestionAnalyzerKey.self] = newValue }
    }
}
