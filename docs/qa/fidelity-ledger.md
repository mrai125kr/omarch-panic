# Amber Phosphor Fidelity Ledger

Date: 2026-08-26

Reference: `assets/concepts/amber-primary.png` (1600×1000)

Live captures:

- `/tmp/omarch-panic-live-1600x1000.png` — title viewport
- `/tmp/omarch-panic-play-1600x1000.png` — live round-one gameplay viewport
- `/tmp/omarch-panic-play-final-1600x1000.png` — post-fix focus/menu check
- `/tmp/omarch-panic-windowed-user-correction-1600x1000.png` — final corrected 1200×750 window, normalized with the 1920×1080 desktop to 1600×1000

The live desktop was 1920×1080. Each full-output capture was normalized to the
accepted concept's 1600×1000 comparison size for a like-for-like QA view.

## Comparison

| Check | Concept evidence | Live-render evidence | Discrepancy and applied fix |
|---|---|---|---|
| Exact visible copy | Compact uppercase HUD and `SPACE RELEASED · RETRACTING ×1.5`. | Title contains `OMARCH PANIC`, `$10M CELEBRATION GAME`, `PRESS SPACE`, and both control lines; play HUD uses the specified code-native inventory. | No unintended copy or non-English text. Secondary-screen copy was checked against the approved specification. |
| First-viewport composition | Centered 16:10 field with deep near-black outer area; board spans roughly x=215–1383. | The game keeps that centered 16:10 composition inside a centered 1200×750 floating window. Compositor evidence reports `at: [360,165]`, `size: [1200,750]`, and `floating: true` on the 1920×1080 output. | Fullscreen was intentionally replaced after explicit user feedback. The game content and internal letterbox remain faithful while the surrounding desktop stays visible. |
| Type scale | Narrow uppercase monospace, compact HUD, dominant but restrained headings. | The system monospace stack preserves the narrow terminal character; title is dominant and HUD remains one line. | The initial HUD stretched too close to the screen edges. HUD and rule margins were changed from 3.2% to 12% to match the concept's compact header span. |
| Locked palette | Near-black brown, phosphor amber, chalk-white live signals, dark ochre rules. | Live pixels retain `#0C0905`, `#F5C66A`, `#FFF9E6`, `#503A1A`, and `#8D6D35`; no multicolor gradient appears. | No deviation. |
| Scanline / sepia portrait treatment | Portrait is amber-sepia, contrasty, and visible only through claimed territory with fine scanlines. | Renderer clips the bundled portrait to claimed-cell rectangles, applies restrained amber tint and scanlines, and shows the patron-name fallback under the identical mask. | The first implementation allowed diagonal cover lines over claimed portrait cells. The texture now clips to unclaimed cells only. |
| Board / letterbox spacing | Board is centered with generous left/right inset and a narrow result strip below. | Live playfield matches the reference inset inside the resizable window and leaves near-black internal letterbox space; retraction label sits in the reserved bottom strip. | Window resizing uniformly scales the 16:10 game root down to the 800×500 minimum without clipping. |
| Player / trail / enemy hierarchy | White square player, bright solid trail, ring-and-core primary enemy, and star-like boundary spark. | Live player is a white nested square; trail is a glowing solid line; primary enemy is a ring with core; spark is a diamond. | Spark rays are intentionally reduced to a diamond at gameplay scale so the boundary hazard remains distinct without obscuring collision position. |
| Motion / retraction feedback | Restrained phosphor glow and a prominent retraction status strip. | Title and result headings pulse at low amplitude; active trail has local glow; retraction increases glow and displays `SPACE RELEASED · RETRACTING ×1.5`. Claimed/unclaimed spans and boundaries are cached per board topology, and the player is interpolated between valid logical cells for render-only smoothness. | The static screenshot cannot show pulse cadence. No shake, strobe, or collision-obscuring motion was introduced. |

## Result

No material visual mismatch remains in the captured title and active-play
viewports. Two intentional deviations remain: the user-requested centered
floating window replaces the concept's fullscreen presentation, and the simpler
diamond spark noted above preserves hazard readability at gameplay scale.
