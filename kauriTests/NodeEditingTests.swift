import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import kauri

// MARK: - Duplicate guard

struct ConceptMatcherTests {
    let titles = ["Friction", "Inclined plane", "Newton's 2nd law", "Normal force", "Vectors"]

    @Test func ignoresCasePunctuationAndSpacing() {
        #expect(ConceptMatcher.isSame("newtons  2ND law", "Newton's 2nd law"))
        #expect(ConceptMatcher.isSame(" Friction ", "friction"))
        #expect(!ConceptMatcher.isSame("Friction", "Fiction"))
        #expect(!ConceptMatcher.isSame("", ""))
    }

    @Test func suggestsCloseNames() {
        #expect(ConceptMatcher.matches(for: "Frictional force", in: titles).contains("Friction"))
        #expect(ConceptMatcher.matches(for: "frction", in: titles) == ["Friction"])
        #expect(ConceptMatcher.matches(for: "incline", in: titles) == ["Inclined plane"])
        #expect(ConceptMatcher.matches(for: "vector", in: titles) == ["Vectors"])
    }

    @Test func exactMatchComesFirst() {
        #expect(ConceptMatcher.matches(for: "normal force", in: titles).first == "Normal force")
        #expect(ConceptMatcher.exactMatch(for: "NORMAL FORCE", in: titles) == "Normal force")
        #expect(ConceptMatcher.exactMatch(for: "Normal", in: titles) == nil)
    }

    @Test func staysQuietForShortOrUnrelatedNames() {
        #expect(ConceptMatcher.matches(for: "fr", in: titles).isEmpty)
        #expect(ConceptMatcher.matches(for: "Photosynthesis", in: titles).isEmpty)
        #expect(ConceptMatcher.matches(for: "Momentum", in: titles).isEmpty)
    }

    @Test func cleansTitles() {
        #expect(ConceptMatcher.cleanTitle("  Work   &\n energy ") == "Work & energy")
        #expect(ConceptMatcher.cleanTitle("   ") == "")
        #expect(ConceptMatcher.cleanTitle(String(repeating: "a", count: 200)).count == 60)
    }

    @Test func editDistanceBasics() {
        #expect(ConceptMatcher.editDistance("kitten", "sitting") == 3)
        #expect(ConceptMatcher.editDistance("", "abc") == 3)
        #expect(ConceptMatcher.editDistance("same", "same") == 0)
    }
}

// MARK: - Placement

struct NodePlacerTests {
    @Test func firstDotGoesInTheCentre() {
        #expect(NodePlacer.spot(existing: []) == CGPoint(x: 0.5, y: 0.5))
    }

    @Test func neverLandsOnAnotherDot() {
        var dots = [CGPoint(x: 0.5, y: 0.5)]
        for _ in 0..<25 {
            let p = NodePlacer.spot(existing: dots)
            #expect(NodePlacer.nearest(p, dots) >= NodePlacer.minGap)
            #expect(p.x >= NodePlacer.margin && p.x <= 1 - NodePlacer.margin)
            #expect(p.y >= NodePlacer.margin && p.y <= 1 - NodePlacer.margin)
            dots.append(p)
        }
    }

    @Test func linkedDotGoesNextToItsNeighbours() {
        let far = [CGPoint(x: 0.1, y: 0.1), CGPoint(x: 0.9, y: 0.9)]
        let anchor = CGPoint(x: 0.9, y: 0.9)
        let p = NodePlacer.spot(existing: far, near: [anchor])
        #expect(NodePlacer.distance(p, anchor) <= 0.3)
        #expect(NodePlacer.nearest(p, far) >= NodePlacer.minGap)
    }

    @Test func sameInputSameSpot() {
        let dots = [CGPoint(x: 0.3, y: 0.4), CGPoint(x: 0.7, y: 0.6), CGPoint(x: 0.5, y: 0.2)]
        #expect(NodePlacer.spot(existing: dots) == NodePlacer.spot(existing: dots))
        #expect(NodePlacer.spot(existing: dots, near: [dots[0]]) == NodePlacer.spot(existing: dots, near: [dots[0]]))
    }

    @Test func clampKeepsDotsInside() {
        let p = NodePlacer.clamp(CGPoint(x: -3, y: 9))
        #expect(p == CGPoint(x: NodePlacer.margin, y: 1 - NodePlacer.margin))
    }

    @Test func screenAndMapPositionsRoundTrip() {
        let vp = MapViewport(area: CGRect(x: 120, y: 80, width: 700, height: 500), zoom: 1.7,
                             pan: CGSize(width: 33, height: -12),
                             content: CGRect(x: 0.2, y: 0.3, width: 0.5, height: 0.4))
        let screen = vp.point(x: 0.42, y: 0.61)
        let back = vp.normalized(from: screen)
        #expect(abs(back.x - 0.42) < 0.0001 && abs(back.y - 0.61) < 0.0001)
    }

    @Test func handMadeDotsGrowWithUse() {
        #expect(Node.derivedImportance(links: 0, questions: 0) == 0)
        #expect(Node.derivedImportance(links: 2, questions: 2) == 0.5)
        #expect(Node.derivedImportance(links: 20, questions: 20) == 1)
    }
}

// MARK: - Editing (real SwiftData, in memory)

@MainActor
struct NodeEditorTests {
    let container: ModelContainer
    let context: ModelContext
    let map: StudyMap

    init() throws {
        container = try ModelContainer(for: ModelContainer.schema,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        context = container.mainContext
        map = StudyMap(name: "Test")
        context.insert(map)
        try context.save()
    }

    private func add(_ title: String) -> Node {
        guard case .created(let node) = NodeEditor.add(title: title, to: map, in: context) else {
            fatalError("expected a new node")
        }
        return node
    }

    private func link(_ a: Node, _ b: Node, _ strength: Double) -> MapLink {
        let l = MapLink(from: a, to: b, strength: strength)
        map.links.append(l)
        try? context.save()
        return l
    }

    @Test func addingCreatesAHandMadeDot() {
        let n = add("  Momentum ")
        #expect(n.title == "Momentum")
        #expect(n.isCustom)
        #expect(map.nodes.count == 1)
        #expect(n.x == 0.5 && n.y == 0.5)
    }

    @Test func addingADuplicateReturnsTheExistingDot() {
        let n = add("Momentum")
        guard case .existing(let same) = NodeEditor.add(title: "momentum", to: map, in: context) else {
            Issue.record("expected existing"); return
        }
        #expect(same.persistentModelID == n.persistentModelID)
        #expect(map.nodes.count == 1)
    }

    @Test func emptyNamesAreRejected() {
        guard case .invalid = NodeEditor.add(title: "   ", to: map, in: context) else {
            Issue.record("expected invalid"); return
        }
        #expect(map.nodes.isEmpty)
    }

    @Test func addingAtAPointUsesIt() {
        guard case .created(let n) = NodeEditor.add(title: "A", at: CGPoint(x: 0.2, y: 0.8), to: map, in: context) else {
            Issue.record("expected created"); return
        }
        #expect(n.x == 0.2 && n.y == 0.8)
    }

    @Test func renameBlocksDuplicates() {
        let a = add("Momentum"), b = add("Impulse")
        guard case .duplicate(let other) = NodeEditor.rename(b, to: "MOMENTUM", in: context) else {
            Issue.record("expected duplicate"); return
        }
        #expect(other.persistentModelID == a.persistentModelID)
        #expect(b.title == "Impulse")
        guard case .renamed = NodeEditor.rename(b, to: "Impulse!", in: context) else {
            Issue.record("expected renamed"); return
        }
        #expect(b.title == "Impulse!")
        guard case .invalid = NodeEditor.rename(b, to: " ", in: context) else {
            Issue.record("expected invalid"); return
        }
    }

    @Test func deletingADotRemovesItsLinksButKeepsQuestions() throws {
        let a = add("A"), b = add("B"), c = add("C")
        _ = link(a, b, 0.5)
        _ = link(b, c, 0.5)
        QuestionLogger.save(existing: nil, imageData: nil, text: "Q", nodes: [a, b], rating: nil,
                            map: map, context: context)
        try context.save()

        NodeEditor.delete(b, in: context)

        #expect(map.nodes.count == 2)
        #expect(map.links.isEmpty)
        #expect(map.questions.count == 1)
        #expect(map.questions[0].nodes.map(\.title) == ["A"])
        #expect(try context.fetchCount(FetchDescriptor<MapLink>()) == 0)
    }

    @Test func mergeMovesLinksAndQuestions() throws {
        let dup = add("Frictional force"), friction = add("Friction"), plane = add("Plane"), normal = add("Normal")
        _ = link(dup, plane, 0.7)          // moves to friction
        _ = link(normal, dup, 0.6)         // moves to friction (other direction)
        QuestionLogger.save(existing: nil, imageData: nil, text: "Q1", nodes: [dup, plane], rating: nil,
                            map: map, context: context)
        try context.save()

        NodeEditor.merge(dup, into: friction, in: context)

        #expect(map.nodes.map(\.title).sorted() == ["Friction", "Normal", "Plane"])
        #expect(map.links.count == 2)
        #expect(map.links.allSatisfy { $0.connects(friction) })
        #expect(map.links.contains { $0.connects(plane) })
        #expect(map.links.contains { $0.connects(normal) })
        #expect(map.questions[0].nodes.map(\.title).sorted() == ["Friction", "Plane"])
        #expect(try context.fetchCount(FetchDescriptor<MapLink>()) == 2)
        #expect(try context.fetchCount(FetchDescriptor<Node>()) == 3)
    }

    @Test func mergeKeepsTheStrongerOfTwoLinksAndDropsSelfLinks() throws {
        let dup = add("Dup"), target = add("Target"), other = add("Other")
        _ = link(dup, other, 0.9)
        let weak = link(target, other, 0.3)
        _ = link(dup, target, 0.8)         // would become target–target: must go

        NodeEditor.merge(dup, into: target, in: context)

        #expect(map.links.count == 1)
        #expect(map.links[0].persistentModelID == weak.persistentModelID)
        #expect(abs(map.links[0].strength - 0.9) < 0.0001)
        #expect(map.links[0].from?.persistentModelID != map.links[0].to?.persistentModelID)
    }

    @Test func mergeDoesNotDuplicateAQuestionsConcept() throws {
        let dup = add("Dup"), target = add("Target")
        QuestionLogger.save(existing: nil, imageData: nil, text: "Q", nodes: [dup, target], rating: nil,
                            map: map, context: context)
        try context.save()
        NodeEditor.merge(dup, into: target, in: context)
        #expect(map.questions[0].nodes.count == 1)
    }

    @Test func mergingADotIntoItselfDoesNothing() {
        let a = add("A")
        NodeEditor.merge(a, into: a, in: context)
        #expect(map.nodes.count == 1)
    }

    @Test func ratingTwoUnlinkedHandMadeDotsLinksThem() throws {
        let a = add("A"), b = add("B")
        QuestionLogger.save(existing: nil, imageData: nil, text: "Q", nodes: [a, b], rating: .nailedIt,
                            map: map, context: context)
        try context.save()
        #expect(map.links.count == 1)
        #expect(a.displayImportance > 0)   // grew: one link + one question
    }
}
