# Kauri — project guide for Claude Code

Read this file fully at the start of every session. Also read `design/README.md` before touching any UI and `docs/DATA_MODEL.md` before touching models.

## What this app is
An iPad study app for high-school students. The student photographs or screenshots a question they worked on; AI digitises it and suggests which syllabus nodes it touched; the student rates how it went. The home screen is one big **map of concept nodes** whose links are red (fading / weak) or green (strong). Link strength **decays over time** and is boosted by good results. The map answers "how ready am I?" without the student managing a schedule.

Principles (do not violate):
- **Minimalist.** The map is always the focus. Nothing becomes a separate page if it can float over the map as a card/sheet.
- **Low friction.** Rating is 3 taps max. No exam dates, no schedules, no self-management features.
- **Familiar.** Sidebar behaves like an AI chat app: "New map" (no name prompt), list of maps, "…" menu (rename, map settings, archive, delete).
- Strength is never colour-only: also line thickness and dashed style (accessibility).

## Stack
- Swift, SwiftUI, SwiftData. Minimum iOS 17. **iPad only** (no iPhone target at this stage).
- No third-party dependencies unless asked.
- AI / photo→question step is **mocked** at first behind a protocol (`QuestionAnalyzer`) returning hard-coded suggestions. Real model comes later.

## Must work on EVERY iPad size
Support all iPads from iPad mini (8.3") to iPad Pro 13", **both orientations**, plus Split View, Slide Over and Stage Manager resizing.
- Never hard-code 1194×834. The mockups use that size only as a design reference.
- Store node positions **normalised (0…1)** in the map's own coordinate space; convert to points at draw time from the available size (`GeometryReader`). Keep a minimum node/label size so small iPads stay legible; allow pinch-zoom and pan on the map.
- Sidebar: use `NavigationSplitView` (collapses automatically in narrow windows). Floating cards: cap width (e.g. `min(620, available - 48)`) and anchor to the bottom of the map.
- Tap targets ≥ 44pt. Use Dynamic Type-friendly fonts (system font, relative sizes).
- Always test in at least: iPad mini, iPad (10th gen), iPad Air 11", iPad Pro 13", in portrait and landscape, and a narrow Split View.
- Camera: use the camera when available, fall back to `PhotosPicker` (simulator has no camera).

## Architecture
- `Models/` SwiftData `@Model` types (see `docs/DATA_MODEL.md`).
- `Features/Map/` canvas, node views, link views, zoom/pan.
- `Features/Sidebar/` maps list, new map, rename.
- `Features/Capture/` camera/photo, after-photo card, rating.
- `Features/Tips/` info-card walkthrough + "?" button.
- `Features/Settings/` per-map settings sheet.
- `Services/` `QuestionAnalyzer` protocol + mock, `MasteryEngine` + `MasteryConfig` (node mastery; pure, unit-tested), `MasteryMigration`, `QuestionLogger` (saves questions, applies ratings to links), `SyllabusCatalog` (built-in syllabi).
- `Features/Archive/` question archive sheet.
- `Features/Nodes/` floating cards for hand-editing dots (`NodeCard`, `ConceptEditorCard`).
- More services: `NodeEditor` (add/rename/move/delete nodes), `NodePlacer` (where a new dot goes), `ConceptMatcher` (duplicate-name guard). All unit tested.
- `kauriTests/` unit tests (Swift Testing), target `kauriTests`. Run: `xcodebuild test -scheme kauri -destination 'platform=iOS Simulator,name=iPad Air 11-inch (M3)'`.
- `DesignSystem/` colours, fonts, spacing, reusable components.
Use SwiftUI previews for every view, with sample data.

## Build & run
```
xcodebuild -scheme kauri -destination 'platform=iOS Simulator,name=iPad Air 11-inch (M3)' build
```
(Check available names with `xcrun simctl list devices available` and adjust.) Build after every meaningful change and fix errors yourself before reporting back.

## Working rules
- Small, focused changes. Build and check it works before reporting back. Never leave a broken build.
- **Never `git commit`, `git merge`, `git push` or create branches.** The user does all of that in GitHub Desktop. Leave changes uncommitted on the current branch.
- The project uses folder-based groups: add files on disk, no project edits needed. Editing `kauri.xcodeproj/project.pbxproj` is allowed when a setting or target needs it (user OK'd, 2026-11-15); keep changes minimal, run `plutil -lint` on it, and build after.
- Match `design/` exactly for colours, spacing, copy and behaviour. If the design is silent, choose the simplest option and say what you chose.
- Keep copy very short ("comically short"). No jargon.
- Ask before adding settings, screens or dependencies that the design doesn't include.
- Pure logic (`StrengthEngine`) gets unit tests.

## Product rules
- Rating (3 levels, outcome-based): **Missed it** (red) · **Got there** (amber) · **Nailed it** (green).
- Mastery is per node (MasteryEngine): neutral (never practised, pale, never red) · weak green · strong green (needs lasting stability, ~2 weeks of spaced success) · fading red · lapsed red (right after Missed it, until the next success). A link shows its weaker node. All tuning numbers live in `MasteryConfig`; change them there only.
- Link colours (from the weaker node): pale thin = not practised; thin green = getting there; thick green = strong; dashed red = fading; thicker dashed red = missed last time.
- Selecting a node on the map during the after-photo card toggles it into the question's concept set.
- Map toolbar: title left; right four equal round buttons — add node ("+"), help ("?"), question history, map settings.
- Sidebar is a fixed 300pt width (not resizable).
- Wording: the concepts on a map are always called **nodes** in the UI (never "dots").
- General settings (gear at the bottom of the sidebar): your name, defaults for new maps (strictness, AI suggestions), show tips again, archived maps (unarchive/delete), version.
- Maps can be hand-made: a new map is blank; add nodes ONLY with "+" (toolbar, top right) or "Add node" in the after-photo card (the new node is selected for that question). No gesture on the map (long-press, pinch, tap) ever adds a node. "Start from a syllabus" is optional.
- Nodes: tap for a small card next to the node (Rename, Questions — that node's question list, Delete); the camera stays. Moving a node never moves or refits the map; it only refits when nodes are added or removed, or on a reset (double-tap out / tips). The tapped node drags straight away; any other node: press-and-hold, then drag. Syllabus maps have "Reset layout" in map settings (hand-made nodes stay put).
- Duplicate guard: names are compared by canonical words (case, punctuation, plurals, "2nd/second/two", "&/and", filler words, word order, British/US spelling). Same → the existing node is used, never a duplicate. A typo apart → "Use X" is the main button, "Add anyway" is small. Related → "Did you mean X?". Different numbers are never matched (1st ≠ 2nd law).
- Node size = practice: rated questions that touched it (single-concept ones too; saved-for-later counts once rated) on a log curve (`NodeSizing`, saturates at 20). Syllabus importance is a head start (up to 60%); hand-made nodes start at the minimum. Dots 16–32pt at zoom 1 and scale with zoom; labels scale too but stay within 85–160%; tap area ≥ 44pt. Size grows with a spring after a question and shrinks if a question is deleted. Colour is strength, size is evidence: fading/lapsed nodes get a red ring so a big node never reads as success. When a node grows, overlapping neighbours are nudged just far enough away.
- New node placement rule: first node centre; next to the nodes it's linked with if added from a question; otherwise the biggest gap. Never on top of another node.
- Per-map settings: Name, Strictness (Relaxed / Standard / Strict presets controlling how readily links turn green and how fast they fade), Syllabus, AI suggestions on/off, Question archive (export/clear), Reset map, Archive/Delete map.
- First launch shows the info-card walkthrough: each card's notch points at its target, with a small amber ring on the spot. No blur, no boxes. The "?" button reopens it. The sidebar stays usable during it; the map is look-only.
- Map: pinch zooms around the fingers, drag pans with glide, double-tap zooms in/out. Layout changes animate; the map never stretches. Node labels have no box — a soft halo in the background colour.

## Change log & decisions
- After each working change, suggest a one-line commit message (what and why) for the user to use in GitHub Desktop. `git log --oneline` is the changelog.
- When we change a product rule, add a line (newest at top) to `docs/DECISIONS.md` and update this file to match.
