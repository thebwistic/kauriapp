# Decisions log

One short line per decision, newest at the top. Format: `YYYY-MM-DD: What. Why.`
When a product rule changes, add a line here and update `CLAUDE.md`.

- 2026-11-15: Map keeps its shape: dots are aspect-fitted (no stretching) and layout changes animate. Sidebar open/close felt jumpy.
- 2026-11-15: Map fits the spread of its dots, not the whole canvas. Fills portrait and landscape without distortion.
- 2026-11-15: Pinch zooms around the fingers with soft limits; drag pans with a glide; double-tap zooms in/out. Zoom felt rough.
- 2026-11-15: Node labels: no pill box, soft background-colour halo instead. Pills looked like a separate layer.
- 2026-11-15: Toolbar has three equal 44pt buttons: help, question history, map settings. Sizes were mismatched; settings belong to each map.
- 2026-11-15: Sidebar gear opens general settings (name, new-map defaults, tips, archived maps, version). Per-map settings moved to the map toolbar.
- 2026-11-15: Archived maps live in general settings, not the sidebar. Keeps the sidebar clean.
- 2026-11-15: "New map" no longer asks for a name; picks "New map", "New map 2"… User found the prompt unnecessary.
- 2026-11-15: Maps can be deleted from the sidebar "…" menu (with confirm), map settings, or general settings (archived). There was no obvious delete.
- 2026-11-15: Switching maps is instant (no animation; fresh screen per map, zoom resets). There was an odd zoom effect.
- 2026-11-15: Tips no longer hide the sidebar; sidebar/toolbar stay usable, map is look-only, card stays in the visible area, zoom resets when tips start.
- 2026-11-15: Deleting/archiving moves to a neighbouring map first, then removes it a moment later. Prevents a crash from views reading a deleted map.
- 2026-11-15: Sample map is seeded only once ever. Deleting every map no longer brings it back on relaunch.
- 2026-11-15: Claude may edit the Xcode project file when needed. User gave permission; done for camera permission, iPad-only and the test target.
- 2026-11-15: iPad only (device family 2), camera permission text "Snap a question to add it to your map.". Matches CLAUDE.md stack rules.
- 2026-11-15: Added kauriTests unit test target and a shared kauri scheme that runs it. StrengthEngine tests now run in Xcode (⌘U).
- 2026-11-15: Strength model: FSRS-style curve with per-link stability (days to 90%). Good results make the next fade slower; see docs/DATA_MODEL.md.
- 2026-11-15: Strictness sets green threshold (0.4 / 0.5 / 0.6) and fade speed (×1.5 / ×1 / ×0.7). One setting, two effects, as the product rules say.
- 2026-11-15: Built-in syllabi (Physics · Mechanics, Chemistry · Bonding, Mathematics · Calculus, Biology · Cells). Maps need concepts before AI can suggest any; real syllabus data later.
- 2026-11-15: Empty map shows "Pick a syllabus to start." + button to settings (replaces "Snap a question to start."). You can't snap until the map has dots.
- 2026-11-15: Choosing a syllabus on a "New map" renames it to the syllabus. One less step.
- 2026-11-15: A question with no existing link between its concepts creates links (nearest neighbour). That's how the map learns new connections.
- 2026-11-15: Rating buttons are disabled until at least one concept is selected. A rating with no concepts would change nothing.
- 2026-11-15: Camera tap = camera if available, else photo library; long-press offers both. Simulator has no camera; low friction on device.
- 2026-11-15: Camera only used when NSCameraUsageDescription is in Info.plist; otherwise photo library. Safety net if the key is ever removed.
- 2026-11-15: Question archive is a sheet with "Saved for later" (tap to rate) and "Rated" sections. Design names the archive but has no mockup.
- 2026-11-15: Export = CSV (date, result, concepts, question) via share sheet. Opens in any spreadsheet.
- 2026-11-15: Map keeps a margin (≤64pt sides, 24pt top/bottom) when placing nodes. Edge labels stay on screen on iPad mini with large text.
- 2026-11-15: Profile row shows a placeholder "You". Design shows a profile but no accounts exist yet.
- 2026-11-15: I (Claude) never commit, merge or push; the user does it in GitHub Desktop. User wants control of the history.
- 2026-11-15: Zoom spreads nodes apart; dots and labels keep their size. Labels stay readable on iPad mini at any zoom.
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
