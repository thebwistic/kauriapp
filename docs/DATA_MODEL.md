# Data model (SwiftData)

```swift
@Model final class StudyMap {
  var name: String
  var createdAt: Date
  var strictness: Strictness        // .relaxed, .standard, .strict
  var aiSuggestionsOn: Bool = true
  var isArchived: Bool = false
  var syllabusID: String?           // built-in syllabus the nodes came from (SyllabusCatalog)
  @Relationship(deleteRule: .cascade) var nodes: [Node] = []
  @Relationship(deleteRule: .cascade) var links: [MapLink] = []
  @Relationship(deleteRule: .cascade) var questions: [LoggedQuestion] = []
}

@Model final class Node {          // a syllabus concept
  var title: String
  var x: Double; var y: Double     // NORMALISED 0...1 map coordinates
  var importance: Double           // syllabus importance, 0...1
  var isCustom: Bool = false       // hand-made by the student
  // displayImportance: syllabus dots use `importance`; hand-made dots use
  // min(1, (links + questions) / 8). This is what drives dot size.
  var map: StudyMap?
  // inverses: outgoingLinks, incomingLinks (cascade), questions
}

@Model final class MapLink {       // relationship between two concepts (not `Link`: clashes with SwiftUI)
  var from: Node?; var to: Node?   // optional: SwiftData-safe; inverses live on Node
  var strength: Double             // 0...1 at lastUpdated
  var stability: Double = 2        // days until strength falls to 90%; grows with good results
  var lastUpdated: Date            // effective strength = decay(strength, since lastUpdated)
  var map: StudyMap?
}

@Model final class LoggedQuestion {
  var createdAt: Date
  var imageData: Data?
  var text: String
  var nodes: [Node]                // concepts it touched
  var rating: Rating?              // nil = saved for later
  var map: StudyMap?
}

enum Rating: String, Codable { case missed, gotThere, nailedIt }
enum Strictness: String, Codable { case relaxed, standard, strict }
```

Code lives in `kauri/Models/`. Seed map + `ModelContainer.preview` in `kauri/Models/SampleData.swift`.

## StrengthEngine (pure, unit-tested) — `kauri/Services/StrengthEngine.swift`
Works on a plain `StrengthEngine.State` (strength, stability, lastUpdated); `MapLink.engineState` bridges to SwiftData.
- `effectiveStrength(state, now, strictness)`: FSRS-style forgetting curve `strength × 1 / (1 + t / (9 × S × k))`, t in days, S = stability, k = strictness decay factor (Relaxed 1.5, Standard 1, Strict 0.7). At t = S×k the link keeps 90%.
- `apply(rating, to: state, now, strictness)`: decay up to now first, then
  - Missed it → strength halves and is capped below the threshold (always red); stability × 0.5.
  - Got there → strength + 25% of the gap to 1; stability × 1.3.
  - Nailed it → strength + 50% of the gap to 1; stability × 2.
- Green threshold: Relaxed 0.4, Standard 0.5, Strict 0.6. Link is **green** at/above, **red** below; thickness 2–5pt by strength; dashed below 70% of the threshold.
- New syllabus links start at 0.25 (red) with stability 2 days.
- Tests: `kauriTests/StrengthEngineTests.swift` (Swift Testing).

## Hand-editing dots — `kauri/Services/NodeEditor.swift`
- `add` (trimmed, max 60 chars; same name ignoring case/punctuation returns the existing dot), `rename` (blocks duplicates), `move`, `delete` (its links go; questions stay).
- `merge(source, into: target)`: source's links re-point to target; a link both had keeps the stronger strength; a link between the two is dropped (no self-links); source's questions gain target; source is deleted.
- Placement (`NodePlacer`): first dot centre; near its linked dots on the side with most room; else the biggest gap. Positions stay within 0.05…0.95.
- Duplicate guard (`ConceptMatcher`): canonical words = lower-case, no punctuation/apostrophes, numbers unified (second/2nd/two → 2), singular, filler words dropped (of, the, and…), a few UK/US spellings unified, sorted. Strengths: **same** (canonical equal → never duplicated), **strong** (whole-name or word-by-word typo), **related** (one name's words all inside the other's, ≥4 letters). Names with different numbers never match.
- `SyllabusCatalog.resetLayout(of:)`: syllabus nodes back to syllabus positions; hand-made nodes untouched.

## Which links a rating changes — `kauri/Services/QuestionLogger.swift`
- Links between two of the question's concepts.
- If there are none, the concepts get linked (each to its nearest other concept), then rated.
- A single concept: all of its links.
- Prerequisite propagation (later): reinforcing an advanced node gives a smaller boost to its foundations.
- Nodes' readiness = aggregate of their links. Never ask for an exam date.
