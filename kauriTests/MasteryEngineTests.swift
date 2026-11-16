import Foundation
import SwiftData
import Testing
@testable import kauri

/// Node mastery: the five review scenarios plus the approved rules
/// (neutral, lapsed, spacing, penalty spread, weaker-node links).
struct MasteryEngineTests {
    typealias E = MasteryEngine
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let day: TimeInterval = 86_400
    let cfg = MasteryConfig.standard

    private func review(_ s: E.State, _ r: Rating, at d: Double, concepts: Int = 1) -> E.State {
        E.apply(r, to: s, now: t0 + d * day, conceptCount: concepts, config: cfg)
    }
    private func status(_ s: E.State, at d: Double) -> E.Status {
        E.status(s, now: t0 + d * day, strictness: .standard, config: cfg)
    }

    // MARK: Neutral

    @Test func neverReviewedIsNeutralForever() {
        let fresh = E.State()
        #expect(status(fresh, at: 0) == .neutral)
        #expect(status(fresh, at: 365) == .neutral)
    }

    // MARK: Scenario 1: one Nailed it

    @Test func oneNailedItIsWeakGreenNotStrong() {
        let s = review(E.State(), .nailedIt, at: 0)
        #expect(status(s, at: 0) == .weak)
        #expect(s.stability < cfg.strongStability(.standard))
    }

    // MARK: Scenario 2: cramming vs spacing

    @Test func crammingBuildsAlmostNothing() {
        var s = review(E.State(), .nailedIt, at: 0)
        let first = s.stability
        s = review(s, .nailedIt, at: 0.02)
        s = review(s, .nailedIt, at: 0.04)
        #expect(s.stability < first * 1.15)
        #expect(status(s, at: 0.05) == .weak)
    }

    @Test func spacingBuildsMuchMore() {
        var crammed = review(E.State(), .nailedIt, at: 0)
        crammed = review(crammed, .nailedIt, at: 0.02)
        crammed = review(crammed, .nailedIt, at: 0.04)
        var spaced = review(E.State(), .nailedIt, at: 0)
        spaced = review(spaced, .nailedIt, at: 7)
        spaced = review(spaced, .nailedIt, at: 14)
        #expect(spaced.stability > crammed.stability * 3)
        #expect(status(spaced, at: 14) == .strong)
    }

    // MARK: Scenario 3: then nothing for 30 days

    @Test func nailedItThenThirtyDaysFadesRed() {
        let s = review(E.State(), .nailedIt, at: 0)
        #expect(status(s, at: 30) == .fading)
    }

    // MARK: Scenario 4 + lapsed state

    @Test func missedAfterLongRunIsRedImmediatelyButKeepsHistory() {
        var s = E.State()
        for d in [0.0, 3, 10, 25, 50] { s = review(s, .nailedIt, at: d) }
        #expect(status(s, at: 50) == .strong)
        let before = s.stability
        s = review(s, .missed, at: 51)
        #expect(status(s, at: 51) == .lapsed)
        #expect(s.stability >= before * 0.5)          // dented, not erased
        #expect(status(s, at: 60) == .lapsed)         // stays red until a success
        s = review(s, .nailedIt, at: 60)
        #expect(!s.lapsed)
        #expect(status(s, at: 60) == .strong || status(s, at: 60) == .weak)
    }

    @Test func gotThereAlsoClearsLapse() {
        var s = review(E.State(), .missed, at: 0)
        #expect(status(s, at: 0) == .lapsed)
        s = review(s, .gotThere, at: 1)
        #expect(!s.lapsed)
    }

    @Test func missedPenaltyShrinksWithMoreConcepts() {
        var s = E.State()
        for d in [0.0, 4, 12] { s = review(s, .nailedIt, at: d) }
        let alone = review(s, .missed, at: 20, concepts: 1)
        let inFour = review(s, .missed, at: 20, concepts: 4)
        #expect(inFour.stability > alone.stability)
        #expect(inFour.lapsed && alone.lapsed)
        #expect(alone.stability >= cfg.minStability)
    }

    // MARK: Scenario 5: links show the weaker node

    @Test func linkTakesTheWeakerNode() {
        var strong = E.State()
        for d in [0.0, 7, 14] { strong = review(strong, .nailedIt, at: d) }
        let weak = review(E.State(), .nailedIt, at: 14)
        let lapsed = review(E.State(), .missed, at: 14)
        let now = t0 + 14 * day
        #expect(E.linkStatus(strong, weak, now: now, strictness: .standard, config: cfg) == .weak)
        #expect(E.linkStatus(strong, lapsed, now: now, strictness: .standard, config: cfg) == .lapsed)
        #expect(E.linkStatus(strong, E.State(), now: now, strictness: .standard, config: cfg) == .neutral)
        #expect(E.linkStatus(strong, strong, now: now, strictness: .standard, config: cfg) == .strong)
    }

    // MARK: Strictness

    @Test func strictIsHarderThanRelaxed() {
        var s = E.State()
        for d in [0.0, 5, 12] { s = review(s, .nailedIt, at: d) }
        let now = t0 + 20 * day
        let order: [E.Status] = [.lapsed, .fading, .weak, .strong]
        let relaxed = order.firstIndex(of: E.status(s, now: now, strictness: .relaxed, config: cfg))!
        let strict = order.firstIndex(of: E.status(s, now: now, strictness: .strict, config: cfg))!
        #expect(relaxed >= strict)
    }

    // MARK: The approved tuning target: days 0, 2, 5, 10

    @Test func scheduleZeroTwoFiveTenTurnsStrongAroundTwoWeeks() {
        let days = [0.0, 2, 5, 10]
        var s = E.State()
        var firstStrong: Double?
        for d in days {
            s = review(s, .nailedIt, at: d)
            if firstStrong == nil, status(s, at: d) == .strong { firstStrong = d }
        }
        // Not strong before the last review; strong from day 10 and still on day 14.
        #expect(firstStrong == 10)
        #expect(status(s, at: 14) == .strong)
    }

    // MARK: Values stay sane

    @Test func valuesStayInRange() {
        var s = E.State()
        for i in 0..<40 { s = review(s, .nailedIt, at: Double(i * 30)) }
        #expect(s.stability <= cfg.maxStability)
        for i in 0..<40 { s = review(s, .missed, at: Double(1200 + i)) }
        #expect(s.stability >= cfg.minStability)
        let r = E.retrievability(s, now: t0 + 5000 * day, strictness: .standard, config: cfg)
        #expect(r > 0 && r <= 1)
    }

    @Test func agingMovesTheClockBack() {
        let s = review(E.State(), .nailedIt, at: 0)
        let aged = E.aged(s, by: 30)
        #expect(aged.lastReviewed == s.lastReviewed!.addingTimeInterval(-30 * day))
        #expect(E.retrievability(aged, now: t0, strictness: .standard, config: cfg)
                < E.retrievability(s, now: t0, strictness: .standard, config: cfg))
        #expect(E.aged(E.State(), by: 30) == E.State())   // neutral stays neutral
    }
}

// MARK: - Migration and ratings on real models

@MainActor
struct MasteryMigrationTests {
    let container: ModelContainer
    let context: ModelContext

    init() throws {
        container = try ModelContainer(for: ModelContainer.schema,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        context = container.mainContext
    }

    @Test func oldLinkStrengthsBecomeNodeColours() throws {
        let map = StudyMap(name: "Old")
        map.masteryVersion = 0                       // made before node mastery
        context.insert(map)
        let a = Node(title: "A", x: 0.2, y: 0.5, importance: 0)
        let b = Node(title: "B", x: 0.5, y: 0.5, importance: 0)
        let c = Node(title: "C", x: 0.8, y: 0.5, importance: 0)
        let d = Node(title: "D", x: 0.5, y: 0.9, importance: 0)   // untouched
        let e = Node(title: "E", x: 0.9, y: 0.9, importance: 0)
        map.nodes = [a, b, c, d, e]
        map.links = [MapLink(from: a, to: b, strength: 0.95), MapLink(from: b, to: c, strength: 0.2),
                     MapLink(from: d, to: e, strength: StrengthEngine.newLinkStrength)]
        try context.save()

        MasteryMigration.migrateAll(in: context)
        let now = Date()

        #expect(map.masteryVersion == MasteryMigration.currentVersion)
        #expect(a.status(now: now) == .strong)       // only strong links
        #expect(b.status(now: now) == .weak)         // (0.95 + 0.2) / 2
        #expect(c.status(now: now) == .fading)       // only a weak link
        #expect(d.status(now: now) == .neutral)      // never practised
        #expect(e.status(now: now) == .neutral)
    }

    @Test func migrationRunsOnlyOnce() throws {
        let map = StudyMap(name: "New")               // new maps are already on v1
        context.insert(map)
        let n = Node(title: "N", x: 0.5, y: 0.5, importance: 0)
        let m = Node(title: "M", x: 0.6, y: 0.5, importance: 0)
        map.nodes = [n, m]
        map.links = [MapLink(from: n, to: m, strength: 0.9)]
        try context.save()
        MasteryMigration.migrateAll(in: context)
        #expect(n.status(now: .now) == .neutral)      // untouched: not an old map
    }

    @Test func sampleMapStartsWithAMixOfColours() throws {
        let map = SampleData.insertPhysicsMap(into: context)
        let statuses = Set(map.nodes.map { $0.status(now: .now) })
        #expect(statuses.contains(.strong) || statuses.contains(.weak))
        #expect(statuses.contains(.fading))
    }

    @Test func ratingUpdatesEveryNodeAndSpreadsAMiss() throws {
        let map = StudyMap(name: "Q")
        context.insert(map)
        let nodes = (0..<4).map { Node(title: "N\($0)", x: 0.2 + Double($0) * 0.2, y: 0.5, importance: 0) }
        map.nodes = nodes
        try context.save()
        QuestionLogger.save(existing: nil, imageData: nil, text: "Q", nodes: nodes, rating: .nailedIt,
                            map: map, context: context)
        #expect(nodes.allSatisfy { $0.status(now: .now) == .weak })
        #expect(map.links.count == 3)                 // concepts got linked
        QuestionLogger.save(existing: nil, imageData: nil, text: "Q2", nodes: [nodes[0]], rating: .missed,
                            map: map, context: context)
        #expect(nodes[0].status(now: .now) == .lapsed)
        #expect(nodes[1].status(now: .now) == .weak)
    }
}

@MainActor
struct DebugAgingTests {
    @Test func ageAllMovesNodeStabilityClockBack() throws {
        let container = try ModelContainer(for: ModelContainer.schema,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let map = StudyMap(name: "Age")
        context.insert(map)
        let practised = Node(title: "P", x: 0.4, y: 0.5, importance: 0)
        let fresh = Node(title: "F", x: 0.6, y: 0.5, importance: 0)
        map.nodes = [practised, fresh]
        try context.save()
        QuestionLogger.save(existing: nil, imageData: nil, text: "Q", nodes: [practised], rating: .nailedIt,
                            map: map, context: context)
        #expect(practised.status(now: .now) == .weak)

        DebugTools.ageAllNodes(by: 30, in: context)

        #expect(practised.status(now: .now) == .fading)
        #expect(fresh.status(now: .now) == .neutral)
    }
}
