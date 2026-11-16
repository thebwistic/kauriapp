import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import kauri

/// Node size = how much practice is behind it (rated questions), on a gentle curve.
struct NodeSizingTests {
    let cfg = NodeSizing.Config.standard
    private func custom(_ n: Int) -> Double { NodeSizing.size(syllabusImportance: nil, ratedQuestions: n) }

    @Test func handMadeNodesStartAtTheMinimum() {
        #expect(custom(0) == 0)
    }

    @Test func firstQuestionsGrowFastLaterOnesBarely() {
        let steps = (0...30).map(custom)
        // Always grows (or stays at max), never shrinks.
        for i in 1..<steps.count { #expect(steps[i] >= steps[i - 1]) }
        let early = steps[5] - steps[0]          // first 5 questions
        let late = steps[30] - steps[25]         // 5 questions much later
        #expect(early > 0.4)
        #expect(late < 0.08)
    }

    @Test func sizeIsCapped() {
        #expect(custom(1_000) <= 1)
        #expect(NodeSizing.size(syllabusImportance: 1, ratedQuestions: 1_000) <= 1)
    }

    @Test func syllabusImportanceIsAHeadStartPracticeAddsToIt() {
        let big = NodeSizing.size(syllabusImportance: 1, ratedQuestions: 0)
        let small = NodeSizing.size(syllabusImportance: 0, ratedQuestions: 0)
        #expect(big > small)
        #expect(big <= cfg.syllabusHeadStart + 0.0001)
        #expect(NodeSizing.size(syllabusImportance: 0.5, ratedQuestions: 3)
                > NodeSizing.size(syllabusImportance: 0.5, ratedQuestions: 0))
        // Practice can always take a node to full size.
        #expect(NodeSizing.size(syllabusImportance: 0, ratedQuestions: cfg.saturation) == 1)
    }

    @Test func diameterRangeAndTapTarget() {
        #expect(NodeDot.diameter(for: 0) == cfg.minDiameter)
        #expect(NodeDot.diameter(for: 1) == cfg.maxDiameter)
        #expect(max(cfg.minDiameter, KauriMetrics.minTap) >= 44)
    }
}

@MainActor
struct NodeSizingModelTests {
    let container: ModelContainer
    let context: ModelContext
    let map: StudyMap

    init() throws {
        container = try ModelContainer(for: ModelContainer.schema,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        context = container.mainContext
        map = StudyMap(name: "Size")
        context.insert(map)
        try context.save()
    }

    private func node(_ t: String, _ x: Double) -> Node {
        let n = Node(title: t, x: x, y: 0.5, importance: 0, isCustom: true)
        map.nodes.append(n)
        return n
    }

    @Test func countsRatedQuestionsIncludingSingleConceptOnes() throws {
        let a = node("A", 0.3)
        QuestionLogger.save(existing: nil, imageData: nil, text: "1", nodes: [a], rating: .gotThere,
                            map: map, context: context)
        let one = a.displayImportance
        #expect(one > 0)
        QuestionLogger.save(existing: nil, imageData: nil, text: "2", nodes: [a], rating: .missed,
                            map: map, context: context)
        #expect(a.displayImportance > one)
    }

    @Test func savedForLaterCountsOnlyOnceRated() throws {
        let a = node("A", 0.3)
        QuestionLogger.save(existing: nil, imageData: nil, text: "later", nodes: [a], rating: nil,
                            map: map, context: context)
        #expect(a.displayImportance == 0)
        let q = try #require(map.questions.first)
        QuestionLogger.save(existing: q, imageData: nil, text: "later", nodes: [a], rating: .nailedIt,
                            map: map, context: context)
        #expect(a.displayImportance > 0)
    }

    @Test func deletingAQuestionShrinksTheNode() throws {
        let a = node("A", 0.3)
        for i in 0..<3 {
            QuestionLogger.save(existing: nil, imageData: nil, text: "\(i)", nodes: [a], rating: .nailedIt,
                                map: map, context: context)
        }
        try context.save()
        let before = a.displayImportance
        context.delete(try #require(map.questions.first))
        try context.save()
        #expect(a.displayImportance < before)
    }
}

/// When a node grows, overlapping neighbours are nudged apart (a little, only if needed).
struct NudgeTests {
    @Test func overlappingNeighbourIsPushedAway() {
        let grown = CGPoint(x: 0.5, y: 0.5)
        let close = CGPoint(x: 0.53, y: 0.5)
        let far = CGPoint(x: 0.9, y: 0.9)
        let moved = NodePlacer.nudgeApart(
            points: ["g": grown, "c": close, "f": far],
            sizes: ["g": 1, "c": 0, "f": 0],
            grown: ["g"])
        #expect(moved["g"] == nil)                   // the grown node stays where the student put it
        #expect(moved["f"] == nil)                   // far nodes don't move
        let c = try! #require(moved["c"])
        #expect(NodePlacer.distance(c, grown) >= NodePlacer.requiredGap(1, 0) - 0.0001)
        #expect(c.x > close.x)                       // pushed away, same direction
    }

    @Test func nothingMovesWhenThereIsRoom() {
        let moved = NodePlacer.nudgeApart(
            points: ["a": CGPoint(x: 0.2, y: 0.5), "b": CGPoint(x: 0.8, y: 0.5)],
            sizes: ["a": 1, "b": 1], grown: ["a"])
        #expect(moved.isEmpty)
    }

    @Test func nudgedNodesStayInside() {
        let moved = NodePlacer.nudgeApart(
            points: ["g": CGPoint(x: 0.94, y: 0.5), "c": CGPoint(x: 0.95, y: 0.5)],
            sizes: ["g": 1, "c": 1], grown: ["g"])
        for p in moved.values {
            #expect(p.x >= NodePlacer.margin && p.x <= 1 - NodePlacer.margin)
        }
    }
}
