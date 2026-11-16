import Foundation

/// Duplicate guard for node names. Pure string logic, unit tested.
///
/// Every name is reduced to a *canonical* set of words:
/// lower-case, no punctuation or apostrophes, numbers unified ("second", "2nd",
/// "two" → "2"), plurals made singular ("vectors" → "vector", "Newton's" → "newton"),
/// filler words dropped ("of", "the", "and"…) and word order ignored.
///
/// - Same canonical words → the **same** node: never created twice.
/// - A typo apart ("Fricton") → a **strong** match: the app pushes you to use it.
/// - Related ("Frictional force" ~ "Friction") → a **suggestion**: "Did you mean…?".
enum ConceptMatcher {

    enum Strength: Int, Comparable {
        case same = 0, strong = 1, related = 2
        static func < (a: Strength, b: Strength) -> Bool { a.rawValue < b.rawValue }
    }

    struct Match: Equatable {
        let title: String
        let strength: Strength
    }

    // MARK: Canonical form

    /// Lower-case, letters and digits only, single spaces. "Newton's 2nd Law " → "newtons 2nd law".
    static func normalize(_ s: String) -> String {
        let folded = s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        var out = ""
        for scalar in folded.unicodeScalars {
            if scalar == "'" || scalar == "’" || scalar == "`" { continue }   // newton's → newtons
            if scalar == "&" || scalar == "+" { out += " and "; continue }
            out += CharacterSet.alphanumerics.contains(scalar) ? String(scalar) : " "
        }
        return out.split(separator: " ").joined(separator: " ")
    }

    private static let numbers: [String: String] = [
        "one": "1", "first": "1", "1st": "1",
        "two": "2", "second": "2", "2nd": "2",
        "three": "3", "third": "3", "3rd": "3",
        "four": "4", "fourth": "4", "4th": "4",
        "five": "5", "fifth": "5", "5th": "5",
        "six": "6", "sixth": "6", "6th": "6",
        "seven": "7", "seventh": "7", "7th": "7",
        "eight": "8", "eighth": "8", "8th": "8",
        "nine": "9", "ninth": "9", "9th": "9",
        "ten": "10", "tenth": "10", "10th": "10",
    ]

    /// Words that don't change what a concept is.
    private static let filler: Set<String> = [
        "the", "a", "an", "of", "and", "in", "on", "to", "for", "with", "by", "at", "from", "vs", "versus",
    ]

    /// A few spellings that mean the same thing.
    private static let variants: [String: String] = [
        "centre": "center", "colour": "color", "fibre": "fiber", "metre": "meter",
        "litre": "liter", "analyse": "analyze", "ionisation": "ionization",
        "optimisation": "optimization", "polarisation": "polarization",
        "eqn": "equation", "eq": "equation", "diagram": "diagram", "diag": "diagram",
    ]

    /// "vectors" → "vector", "properties" → "property", "glasses" → "glass".
    /// Leaves words like "mitosis", "radius", "gas", "process" alone.
    static func singular(_ w: String) -> String {
        guard w.count > 3, w.allSatisfy(\.isLetter) else { return w }
        if w.hasSuffix("ies"), w.count > 4 { return String(w.dropLast(3)) + "y" }
        if w.hasSuffix("sses") { return String(w.dropLast(2)) }
        for end in ["xes", "ches", "shes", "zes"] where w.hasSuffix(end) { return String(w.dropLast(2)) }
        if w.hasSuffix("s"), !w.hasSuffix("ss"), !w.hasSuffix("us"), !w.hasSuffix("is") {
            return String(w.dropLast())
        }
        return w
    }

    /// The canonical words of a name, sorted. Empty if nothing meaningful.
    static func canonicalWords(_ s: String) -> [String] {
        let words = normalize(s).split(separator: " ").map(String.init)
        let mapped = words.compactMap { raw -> String? in
            if let n = numbers[raw] { return n }
            if filler.contains(raw) { return nil }
            let w = singular(raw)
            return variants[w] ?? w
        }
        // A name that is *only* filler (e.g. "The") keeps its words, so it isn't empty.
        let result = mapped.isEmpty ? words : mapped
        return result.sorted()
    }

    static func canonical(_ s: String) -> String { canonicalWords(s).joined(separator: " ") }

    // MARK: Comparing

    /// Same concept: same canonical words.
    static func isSame(_ a: String, _ b: String) -> Bool {
        let ca = canonical(a)
        return !ca.isEmpty && ca == canonical(b)
    }

    /// The title in `titles` that is the same concept as `name`, if any.
    static func exactMatch(for name: String, in titles: [String]) -> String? {
        titles.first { isSame($0, name) }
    }

    /// How close two names are, or nil if unrelated.
    static func strength(_ a: String, _ b: String) -> Strength? {
        let wa = canonicalWords(a), wb = canonicalWords(b)
        guard !wa.isEmpty, !wb.isEmpty else { return nil }
        if wa == wb { return .same }
        // Different numbers = different concepts ("Newton's 1st law" ≠ "Newton's 2nd law").
        let na = wa.filter { $0.allSatisfy(\.isNumber) }, nb = wb.filter { $0.allSatisfy(\.isNumber) }
        if !na.isEmpty, !nb.isEmpty, na != nb { return nil }

        // Whole-name typo: "fricton" / "friction", "newton 2 lw" / "newton 2 law".
        let ja = wa.joined(separator: " "), jb = wb.joined(separator: " ")
        let shortest = min(ja.count, jb.count)
        if shortest >= 4 {
            let allowed = shortest >= 12 ? 2 : 1
            if abs(ja.count - jb.count) <= allowed, editDistance(ja, jb) <= allowed { return .strong }
        }

        // Word by word: each word of the shorter name must match a word of the longer.
        let (short, long) = wa.count <= wb.count ? (wa, wb) : (wb, wa)
        var remaining = long
        var allExact = true
        for w in short {
            if let i = remaining.firstIndex(of: w) {
                remaining.remove(at: i)
            } else if let i = remaining.firstIndex(where: { wordsClose(w, $0) }) {
                remaining.remove(at: i)
                allExact = false
            } else {
                return nil
            }
        }
        // Same number of words, each a typo apart → strong. Otherwise related.
        if short.count == long.count, short.count > 0 { return allExact ? .same : .strong }
        // "Friction" inside "Friction force": related, but only if the shared part means something.
        return short.joined().count >= 4 ? .related : nil
    }

    /// Two single words that are clearly the same word.
    private static func wordsClose(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let shortest = min(a.count, b.count)
        guard shortest >= 4 else { return false }
        // "frictional" / "friction", "incline" / "inclined"
        if shortest >= 5, a.prefix(5) == b.prefix(5) { return true }
        if a.hasPrefix(b) || b.hasPrefix(a) { return true }
        return editDistance(a, b) <= (shortest >= 8 ? 2 : 1)
    }

    /// Existing titles close to `name`, closest first (at most `limit`).
    /// Nothing is suggested until 3 characters are typed.
    static func matches(for name: String, in titles: [String], limit: Int = 3) -> [Match] {
        guard normalize(name).count >= 3 else { return [] }
        var found: [Match] = []
        for title in titles {
            if let s = strength(name, title) { found.append(Match(title: title, strength: s)) }
        }
        found.sort { a, b in
            if a.strength != b.strength { return a.strength < b.strength }
            return a.title.count < b.title.count
        }
        return Array(found.prefix(limit))
    }

    /// Levenshtein distance.
    static func editDistance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var prev = Array(0...b.count)
        var cur = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            cur[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                cur[j] = Swift.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
            }
            swap(&prev, &cur)
        }
        return prev[b.count]
    }

    /// Trimmed, single-spaced, at most 60 characters. Empty string if nothing usable.
    static func cleanTitle(_ s: String) -> String {
        let t = s.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return String(t.prefix(60))
    }
}
