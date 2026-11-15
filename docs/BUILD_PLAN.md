# Build plan — give Claude Code these one at a time

Start each with: "Read CLAUDE.md and design/README.md first." Build, fix errors, commit after each.

1. **Models + sample data.** Create the SwiftData models in docs/DATA_MODEL.md and a seeded "Physics · Mechanics" map (Friction, Inclined plane, Newton's 2nd law, Normal force, Free-body diagrams, Vectors, Work & energy, Circular motion, with links like the mockup). Add a preview helper.
2. **Design system.** Colours, fonts, card and button styles from design/README.md.
3. **Map canvas.** Draw nodes, labels, links from normalised coordinates, adaptive to any size, with pan/zoom. Match design/mockups/iPad-Home.dc.html. Preview at iPad mini and iPad Pro 13", portrait and landscape.
4. **Sidebar + toolbar.** NavigationSplitView, New map, select/rename map, "?" and archive buttons.
5. **StrengthEngine + tests.**
6. **Capture flow.** Camera/PhotosPicker, mock QuestionAnalyzer, after-photo floating card with node selection on the map, 3 rating buttons, saves LoggedQuestion and updates links.
7. **Info cards.** Blur + spotlight + notch card, first-launch and "?" re-open.
8. **Per-map settings sheet.**
9. **Question archive.**
10. **Polish:** animations (fading, node pop), accessibility, Stage Manager / Split View testing.
