import Foundation

/// Duplicate guard for concept names: "Frictional force — did you mean Friction?"
/// Pure string logic, unit tested.
enum ConceptMatcher {

    /// Lower-case, letters and digits only, single spaces. "Newton's 2nd Law " → "newtons 2nd law".
    static func normalize(_ s: String) -> String {
        let folded = s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        let kept = folded.unicodeScalars.map { scalar -> Character in
            if CharacterSet.alphanumerics.contains(scalar) { return Character(scalar) }
            if scalar == "'" || scalar == "’" { return "\u{0}" }   // drop apostrophes: newton's → newtons
            return " "
        }
        return String(kept.filter { $0 != "\u{0}" })
            .split(separator: " ").joined(separator: " ")
    }

    /// Same concept, ignoring case, punctuation and spacing.
    static func isSame(_ a: String, _ b: String) -> Bool {
        let na = normalize(a)
        return !na.isEmpty && na == normalize(b)
    }

    /// The title in `titles` that is the same concept as `name`, if any.
    static func exactMatch(for name: String, in titles: [String]) -> String? {
        titles.first { isSame($0, name) }
    }

    /// Existing titles close to `name`, best first (at most `limit`).
    /// Nothing is suggested until 3 characters are typed.
    static func matches(for name: String, in titles: [String], limit: Int = 3) -> [String] {
        let query = normalize(name)
        guard query.count >= 3 else { return [] }
        let scored = titles.compactMap { title -> (String, Int)? in
            guard let s = score(query, normalize(title)) else { return nil }
            return (title, s)
        }
        return scored
            .sorted { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0.count < $1.0.count }
            .prefix(limit)
            .map(\.0)
    }

    /// Lower is closer; nil = not similar.
    static func score(_ a: String, _ b: String) -> Int? {
        guard !a.isEmpty, !b.isEmpty else { return nil }
        if a == b { return 0 }
        let (short, long) = a.count <= b.count ? (a, b) : (b, a)
        if short.count >= 3, long.contains(short) { return 1 }
        // A shared meaningful word, or two words with the same first 5 letters
        // ("frictional" / "friction").
        let wa = a.split(separator: " ").map(String.init).filter { $0.count >= 4 }
        let wb = b.split(separator: " ").map(String.init).filter { $0.count >= 4 }
        for x in wa {
            for y in wb where x == y || (x.count >= 5 && y.count >= 5 && x.prefix(5) == y.prefix(5)) {
                return 2
            }
        }
        // A typo or two ("frction" / "friction").
        let allowed = max(1, min(a.count, b.count) / 5)
        if abs(a.count - b.count) <= allowed, editDistance(a, b) <= allowed { return 3 }
        return nil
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
