# Data model (SwiftData)

```swift
@Model final class StudyMap {
  var name: String
  var createdAt: Date
  var strictness: Strictness        // .relaxed, .standard, .strict
  var aiSuggestionsOn: Bool = true
  var isArchived: Bool = false
  @Relationship(deleteRule: .cascade) var nodes: [Node] = []
  @Relationship(deleteRule: .cascade) var links: [MapLink] = []
  @Relationship(deleteRule: .cascade) var questions: [LoggedQuestion] = []
}

@Model final class Node {          // a syllabus concept
  var title: String
  var x: Double; var y: Double     // NORMALISED 0...1 map coordinates
  var importance: Double           // drives dot size, 0...1
  var map: StudyMap?
  // inverses: outgoingLinks, incomingLinks (cascade), questions
}

@Model final class MapLink {       // relationship between two concepts (not `Link`: clashes with SwiftUI)
  var from: Node?; var to: Node?   // optional: SwiftData-safe; inverses live on Node
  var strength: Double             // 0...1 at lastUpdated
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

## StrengthEngine (pure, unit-tested)
- `effectiveStrength(link, now)`: exponential forgetting curve from `strength` and elapsed time; stability grows each time the link is reinforced (spaced-repetition style, FSRS-inspired). Strictness scales the decay rate and the green threshold.
- `apply(rating, to: links)`: Missed it → big drop / mark red; Got there → small boost; Nailed it → larger boost and longer stability.
- Link is **green** above the strictness threshold, **red** below; draw thickness ∝ strength, dashed when weak.
- Prerequisite propagation (later): reinforcing an advanced node gives a smaller boost to its foundations.
- Nodes' readiness = aggregate of their links. Never ask for an exam date.
