# Decisions log

One short line per decision, newest at the top. Format: `YYYY-MM-DD: What. Why.`
When a product rule changes, add a line here and update `CLAUDE.md`.

- 2026-11-15: Light colours only for now. The design has no dark palette; revisit before release.
- 2026-11-15: Small visual buttons (close 32pt, tips 40pt) keep a 44pt tap area. Matches design and the ≥44pt rule.
- 2026-11-15: Text sizes match the mockups but scale with Dynamic Type. Accessibility without changing the look.
- 2026-11-15: Link model named `MapLink`, with optional `from`/`to` and inverses on `Node`. `Link` clashes with SwiftUI; optionals keep SwiftData safe.
- 2026-11-15: Sample map is seeded on first launch when the store is empty. App opens on something real; no empty state yet.
- 2026-11-15: Keep a decisions log and commit after every working change. Project will change often; git shows what, this file shows why.
- 2026-11-15: Rating is 3 levels (Missed it / Got there / Nailed it). Less friction, 3 taps max.
- 2026-11-15: No exam dates or schedules. Readiness comes from the map, not self-management.
- 2026-11-15: iPad only, iOS 17+. Focus; no iPhone target for now.
- 2026-11-15: Node positions stored normalised (0…1). Must adapt to every iPad size and multitasking.
- 2026-11-15: AI photo→question step is mocked behind `QuestionAnalyzer`. Real model comes later.
