# Design reference

`mockups/*.dc.html` are the source mockups (open in a browser or read the markup; coordinates and colours are exact). They were drawn at **1194×834** (iPad 11" landscape). **Treat that as a reference layout, not a fixed size** — the app must adapt to every iPad (see CLAUDE.md).

| File | Screen |
|---|---|
| iPad-Home.dc.html | Home: sidebar + map + camera button |
| iPad-Capture.dc.html | After photo: floating card over the map, selected nodes ringed amber, others dimmed |
| iPad-Cards.dc.html | Info cards (5 steps) with blur, spotlight and pointer |
| Cards-Overview.dc.html | All five info cards side by side |

## Colour tokens (Kauri)
| Token | Hex | Use |
|---|---|---|
| background | #F7F4EC | map canvas (with subtle dot grid #E1DBCB) |
| sidebar | #EDE9DD | sidebar |
| surface | #FFFDF8 | cards, buttons |
| hairline | #DDD7C7 / #E3DDCE | borders |
| ink | #1B2620 | primary text |
| muted | #5C625A | secondary text |
| primary green | #2F5D46 | buttons, camera |
| node green | #1F3A2D | nodes |
| link strong | #2F8F5B | strong links |
| link fading | #CF5B43 | fading / missed |
| amber | #D9A441 | selection rings, "Got there" |

Fonts: system (SF Pro). Corner radii: cards 24, buttons 12–14, pills 10. Card shadow: 0 20 50 rgba(27,38,32,.2).

## Behaviour notes
- Sidebar: hide-sidebar button, "New map", "Maps" list (selected row tinted, "…" options), profile + settings at bottom.
- Toolbar: map title left; right: "?" tips, question history, map settings — all 44pt round buttons.
- Camera button: 80pt green circle in a 96pt ring, bottom-centre of the map.
- After-photo card: floats over the map (map stays visible, unselected nodes at 40% opacity): header "New question" / "Save for later" / close; thumbnail + question text; "concepts · tap the map to change"; three rating buttons.
- Node size reflects importance (16–30pt in the mockup). Labels sit under the dot with a soft background-colour halo (no pill box — cleaner than the mockup's pills).
- Info cards: 5 steps (This is your map / Green = strong / Red = fading / Snap a question / Rate it. Done.), slight blur behind (~3pt), target stays sharp, card has a notch pointing at it; Skip + Next + dots.

## In code
Tokens and components live in `kauri/DesignSystem/` (`KauriColor`, `.kauriFont(_:)`, `KauriMetrics`, `KauriCard`, button styles, `KauriRatingRow`, `KauriCameraButton`, `KauriLabelPill`). Run the app with the `-gallery` launch argument (Debug only) to see them all on one screen.
