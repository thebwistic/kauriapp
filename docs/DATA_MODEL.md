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

## Mastery lives on nodes — `kauri/Services/MasteryEngine.swift`
Node fields: `masteryStability` (days to 90% recall; 0 = never practised), `lastReviewed`, `reviewCount`, `lapsed`.
All tuning numbers are in `MasteryConfig` (same file).

- Recall now: `R = 1 / (1 + days ÷ (9 × S × decay))`, decay by strictness (Relaxed 1.5, Standard 1, Strict 0.75).
- First review sets S: Nailed 3d, Got there 2d, Missed 1d.
- Success (spacing-aware): `S × (1 + gain × min(3, (1 − R) / 0.1))`, gain Nailed 0.8 / Got there 0.4. Same-hour repeats add ~nothing.
- Missed: `S × (1 − 0.4 / √concepts)` (min 1d) and the node is **lapsed** until its next success.
- Status, worst → best: **lapsed** (red) · **fading** (R < threshold, red) · **neutral** (never practised: pale, never red) · **weak** (green, thin) · **strong** (green, thick; needs S ≥ 7 / 10 / 14 days by strictness). Thresholds R ≥ 0.70 / 0.80 / 0.85.
- A rating updates every node in the question; the concepts also get linked.
- **Links store no mastery.** A link shows `min(statusA, statusB)`; neutral if either end is neutral.
- Tuning check: reviews on days 0, 2, 5, 10 (all Nailed it) → S 3, 4.7, 7.1, 11.3 → strong from day 10.
- `MasteryMigration` (v1): maps made before this seed node mastery from the mean of their old link strengths, once. `StudyMap.masteryVersion`.
- Debug (test builds): Settings → Debug → "Age all nodes by 1/7 days" moves every `lastReviewed` back.
- `StrengthEngine` (old link model) is kept only for the migration.

## Node size — `kauri/Services/NodeSizing.swift`
- `size = head + (1 − head) × min(1, ln(1 + n) / ln(1 + 20))`; n = rated questions, head = syllabus importance × 0.6 (0 for hand-made).
- Diameter 16–32pt. `NodePlacer.nudgeApart` pushes overlapping neighbours away from nodes that grew (gap 0.07 + 0.02 × (sizeA + sizeB)).

## Hand-editing dots — `kauri/Services/NodeEditor.swift`
- `add` (trimmed, max 60 chars; same name ignoring case/punctuation returns the existing dot), `rename` (blocks duplicates), `move`, `delete` (its links go; questions stay).
- Placement (`NodePlacer`): first dot centre; near its linked dots on the side with most room; else the biggest gap. Positions stay within 0.05…0.95.
- Duplicate guard (`ConceptMatcher`): canonical words = lower-case, no punctuation/apostrophes, numbers unified (second/2nd/two → 2), singular, filler words dropped (of, the, and…), a few UK/US spellings unified, sorted. Strengths: **same** (canonical equal → never duplicated), **strong** (whole-name or word-by-word typo), **related** (one name's words all inside the other's, ≥4 letters). Names with different numbers never match.
- `SyllabusCatalog.resetLayout(of:)`: syllabus nodes back to syllabus positions; hand-made nodes untouched.

## Which links a rating changes — `kauri/Services/QuestionLogger.swift`
- Links between two of the question's concepts.
- If there are none, the concepts get linked (each to its nearest other concept), then rated.
- A single concept: all of its links.
- Prerequisite propagation (later): reinforcing an advanced node gives a smaller boost to its foundations.
- Nodes' readiness = aggregate of their links. Never ask for an exam date.
