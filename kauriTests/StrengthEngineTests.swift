import Foundation
import Testing
@testable import kauri

/// Unit tests for the pure strength logic (decay + boost).
struct StrengthEngineTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let day: TimeInterval = 86_400

    private func state(_ strength: Double, stability: Double = 2) -> StrengthEngine.State {
        .init(strength: strength, stability: stability, lastUpdated: t0)
    }

    // MARK: Decay

    @Test func noTimePassedMeansNoDecay() {
        #expect(StrengthEngine.effectiveStrength(state(0.8), now: t0) == 0.8)
    }

    @Test func strengthFadesOverTime() {
        let s = state(0.8)
        let later = StrengthEngine.effectiveStrength(s, now: t0 + 10 * day)
        let muchLater = StrengthEngine.effectiveStrength(s, now: t0 + 60 * day)
        #expect(later < 0.8)
        #expect(muchLater < later)
        #expect(muchLater > 0)
    }

    @Test func stabilityIsDaysToNinetyPercent() {
        let s = state(1, stability: 5)
        let value = StrengthEngine.effectiveStrength(s, now: t0 + 5 * day)
        #expect(abs(value - 0.9) < 0.0001)
    }

    @Test func higherStabilityFadesSlower() {
        let weak = StrengthEngine.effectiveStrength(state(0.8, stability: 2), now: t0 + 20 * day)
        let solid = StrengthEngine.effectiveStrength(state(0.8, stability: 20), now: t0 + 20 * day)
        #expect(solid > weak)
    }

    @Test func clockGoingBackwardsDoesNotBoost() {
        #expect(StrengthEngine.effectiveStrength(state(0.6), now: t0 - 5 * day) == 0.6)
    }

    // MARK: Strictness

    @Test func strictFadesFasterThanRelaxed() {
        let s = state(0.8)
        let at = t0 + 15 * day
        let relaxed = StrengthEngine.effectiveStrength(s, now: at, strictness: .relaxed)
        let standard = StrengthEngine.effectiveStrength(s, now: at, strictness: .standard)
        let strict = StrengthEngine.effectiveStrength(s, now: at, strictness: .strict)
        #expect(relaxed > standard)
        #expect(standard > strict)
    }

    @Test func strictNeedsMoreToTurnGreen() {
        let s = state(0.55)
        #expect(StrengthEngine.isStrong(s, now: t0, strictness: .relaxed))
        #expect(StrengthEngine.isStrong(s, now: t0, strictness: .standard))
        #expect(!StrengthEngine.isStrong(s, now: t0, strictness: .strict))
    }

    // MARK: Ratings

    @Test func missedDropsStrengthAndTurnsRed() {
        for strictness in Strictness.allCases {
            let after = StrengthEngine.apply(.missed, to: state(0.95), now: t0, strictness: strictness)
            #expect(after.strength < 0.95)
            #expect(!StrengthEngine.isStrong(after, now: t0, strictness: strictness))
        }
    }

    @Test func missedShortensStability() {
        let after = StrengthEngine.apply(.missed, to: state(0.6, stability: 10), now: t0)
        #expect(after.stability < 10)
    }

    @Test func gotThereIsSmallBoost_nailedItIsBigger() {
        let start = state(0.4, stability: 4)
        let got = StrengthEngine.apply(.gotThere, to: start, now: t0)
        let nailed = StrengthEngine.apply(.nailedIt, to: start, now: t0)
        #expect(got.strength > 0.4)
        #expect(nailed.strength > got.strength)
        #expect(got.stability > 4)
        #expect(nailed.stability > got.stability)
    }

    @Test func ratingAppliesDecayFirst() {
        let start = state(0.9, stability: 2)
        let soon = StrengthEngine.apply(.gotThere, to: start, now: t0 + day)
        let late = StrengthEngine.apply(.gotThere, to: start, now: t0 + 90 * day)
        #expect(late.strength < soon.strength)
        #expect(late.lastUpdated == t0 + 90 * day)
    }

    @Test func repeatedNailedItTurnsANewLinkGreen() {
        var s = state(StrengthEngine.newLinkStrength, stability: StrengthEngine.defaultStability)
        #expect(!StrengthEngine.isStrong(s, now: t0))
        s = StrengthEngine.apply(.nailedIt, to: s, now: t0)
        s = StrengthEngine.apply(.nailedIt, to: s, now: t0 + day)
        #expect(StrengthEngine.isStrong(s, now: t0 + day))
    }

    @Test func valuesStayInRange() {
        var s = state(1, stability: 300)
        for _ in 0..<20 { s = StrengthEngine.apply(.nailedIt, to: s, now: t0) }
        #expect(s.strength <= 1)
        #expect(s.stability <= StrengthEngine.maxStability)
        for _ in 0..<20 { s = StrengthEngine.apply(.missed, to: s, now: t0) }
        #expect(s.strength >= 0)
        #expect(s.stability >= StrengthEngine.minStability)
    }

    // MARK: Readiness

    @Test func readinessIsMeanOfLinks() {
        let r = StrengthEngine.readiness(of: [state(0.2), state(0.8)], now: t0)
        #expect(abs(r - 0.5) < 0.0001)
        #expect(StrengthEngine.readiness(of: [], now: t0) == 0)
    }
}
