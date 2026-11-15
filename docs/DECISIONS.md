# Decisions log

One short line per decision, newest at the top. Format: `YYYY-MM-DD: What. Why.`
When a product rule changes, add a line here and update `CLAUDE.md`.

- 2026-11-15: "New map" creates an empty map and opens Rename straight away. Like starting a new chat; one step to name it.
- 2026-11-15: Map "…" menu has only Rename for now. Archive/Delete live in per-map settings (step 8).
- 2026-11-15: Profile row shows a placeholder "You"; Settings button does nothing until step 8. Design shows a profile but no profile feature exists.
- 2026-11-15: Empty map shows "Snap a question to start." Design is silent; kept comically short.
- 2026-11-15: I (Claude) never commit, merge or push; the user does it in GitHub Desktop. User wants control of the history.
- 2026-11-15: Zoom spreads nodes apart; dots and labels keep their size. Labels stay readable on iPad mini at any zoom.
- 2026-11-15: Double-tap the map to reset zoom and pan. Easy way back; design is silent.
- 2026-11-15: Links: green ≥ 0.5 strength, red below; 2–5pt thick by strength; dashed below 0.35. Temporary until StrengthEngine (step 5) sets threshold by strictness.
- 2026-11-15: Map draws edge to edge, but nodes are laid out inside the safe area. Nothing starts hidden under the floating sidebar.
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
