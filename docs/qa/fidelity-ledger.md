# Phosphor-Terminal Fidelity Ledger

Date: 2026-08-26

Reference: `assets/concepts/amber-primary.png` (1600×1000)

Live captures:

- `/tmp/omarch-panic-live-1600x1000.png` — title viewport
- `/tmp/omarch-panic-play-1600x1000.png` — live round-one gameplay viewport
- `/tmp/omarch-panic-play-final-1600x1000.png` — post-fix focus/menu check
- `/tmp/omarch-panic-windowed-user-correction-1600x1000.png` — final corrected 1200×750 window, normalized with the 1920×1080 desktop to 1600×1000
- `/tmp/omarch-panic-palette-bridge-before.png` — active shell palette
- `/tmp/omarch-panic-palette-bridge-test.png` — temporary purple palette pushed through the shell theme IPC
- `/tmp/omarch-panic-palette-bridge-restored.png` — original palette restored after the live binding check
- `/tmp/omarch-panic-task7a-live-smoke-refreshed.png` — accepted direct 1200×750 implementation capture after the live gameplay-tuning reload; source for `preview.webp`
- `/tmp/omarch-panic-qa-16x9-gameplay-claimed.png` — enabled-overlay Round 1 gameplay at 1280×720 after a live 2% claim
- `/tmp/omarch-panic-qa-16x10-gameplay-claimed-final.png` — enabled-overlay Round 1 gameplay at 1200×750
- `/tmp/omarch-panic-qa-mask-harness-16x9.png` — installed-renderer Round 1 mask inspection at 1280×720 and 16% claimed
- `/tmp/omarch-panic-qa-mask-harness-16x10.png` — installed-renderer Round 1 mask inspection at 1200×750 and 16% claimed

The live desktop was 1920×1080. Each full-output capture was normalized to the
accepted concept's 1600×1000 comparison size for a like-for-like QA view.

## Comparison

| Check | Concept evidence | Live-render evidence | Discrepancy and applied fix |
|---|---|---|---|
| Exact visible copy | Compact uppercase HUD and `SPACE RELEASED · RETRACTING ×1.5`. | Title contains `OMARCH PANIC`, `$10M CELEBRATION GAME`, `PRESS SPACE`, and both control lines. The accepted play capture shows the exact compact inventory `R01 · JASON FRIED`, `CLAIM 0%`, `TIME 01:18`, and `LIFE ◆◆◆`, plus the two-line English control hint. | No unintended copy or non-English text remains. The implementation intentionally shows the contextual control hint in Round 1 and after five seconds stationary on a starting boundary; movement hides it. Secondary-screen and ending copy were checked against the approved specification. |
| First-viewport composition | Centered 16:10 field with deep near-black outer area; board spans roughly x=215–1383. | The game keeps that centered 16:10 composition inside a centered 1200×750 floating window. Compositor evidence reports `at: [360,180]`, `size: [1200,750]`, and `floating: true` in the 1920×1050 usable area below the shell bar. | Fullscreen was intentionally replaced after explicit user feedback. The game content and internal letterbox remain faithful while the surrounding desktop stays visible. |
| Type scale | Narrow uppercase monospace, compact HUD, dominant but restrained headings. | The system monospace stack preserves the narrow terminal character; title is dominant and HUD remains one line. | The initial HUD stretched too close to the screen edges. HUD and rule margins were changed from 3.2% to 12% to match the concept's compact header span. |
| Live shell palette | The concept uses near-black, phosphor amber, chalk-white signals, and dark ochre rules. | Background, accent, foreground, and urgent roles bind to `qs.Commons.Color`; muted rules and texture tones derive from those live values. A temporary theme push changed the sampled game background from `rgb(6,11,30)` to `rgb(18,9,26)`, and restoring the shell theme returned it to `rgb(6,11,30)`. | The locked amber palette was intentionally superseded by explicit user direction. Purple Omarchy fallbacks apply only when a shell role is missing, transparent, or fails minimum contrast; the terminal hierarchy remains intact. |
| Scanline / portrait treatment | Portrait is amber-sepia, contrasty, and visible only through claimed territory with fine scanlines. | Renderer clips each bundled generated portrait to claimed-cell rectangles, applies a restrained active-accent tint and scanlines, and shows the patron-name fallback under the identical mask. | The first implementation allowed diagonal cover lines over claimed portrait cells; the texture now clips to unclaimed cells only. Fixed sepia hue was intentionally adapted to the active theme while retaining the monochrome, scanline-treated material. |
| Board / letterbox spacing | Board is centered with generous left/right inset and a narrow result strip below. | Live playfield matches the reference inset inside the resizable window and leaves near-black internal letterbox space; retraction label sits in the reserved bottom strip. | Window resizing uniformly scales the 16:10 game root down to the 800×500 minimum without clipping. |
| Player / trail / enemy hierarchy | White square player, bright solid trail, ring-and-core primary enemy, and star-like boundary spark. | Live player is a white nested square; trail is a glowing solid line; primary enemy is a ring with core; spark is a diamond. | Spark rays are intentionally reduced to a diamond at gameplay scale so the boundary hazard remains distinct without obscuring collision position. |
| Motion / retraction feedback | Restrained phosphor glow and a prominent retraction status strip. | Title and result headings pulse at low amplitude; active trail has local glow; retraction increases glow and displays `SPACE RELEASED · RETRACTING ×1.5`. Retraction remains exactly 1.5× normal player distance, and re-pressing Space resumes from the current tail. Claimed/unclaimed spans and boundaries are cached per board topology, and the player is interpolated between valid logical cells for render-only smoothness. | The static screenshot cannot show pulse cadence. No shake, strobe, or collision-obscuring motion was introduced. Held-Space continuation after a non-clearing closure is an intentional user-directed behavior addition and does not change the visual hierarchy. |

## Result

No material visual mismatch remains in the captured title and active-play
viewports. Three intentional, user-directed deviations remain: the centered
1200×750 floating window replaces the concept's fullscreen presentation, the
live active-theme palette with a contrast-checked purple fallback replaces locked
amber, and the simpler diamond spark preserves hazard readability at gameplay
scale. Gameplay also follows the later user-directed 95% clear goal, offensive
enemy capture, and held-Space claim chaining; these do not introduce a visual
fidelity mismatch.

## Final responsive QA

The final enabled plugin was inspected live on the 1920×1080 Omarchy desktop
using three resizable viewport classes. The same game root calculation used by
the shipped overlay produced these captures:

| Viewport class | Live window evidence | Centered 16:10 game root | Result |
|---|---|---|---|
| 16:9 | `/tmp/omarch-panic-qa-16x9-gameplay-claimed.png`, enabled overlay at 1280×720; `/tmp/omarch-panic-qa-mask-harness-16x9.png`, installed renderer at the same size | 1152×720 at x=64 | Actual Round 1 HUD, board, two primaries, boundary spark, player, and minimum type remained readable and unclipped. The enabled overlay records a successful 2% top-left claim. The installed-renderer capture expands the same claim-mask path to 16%, making Jason Fried's bundled portrait, horizontal scanlines, and cell-aligned mask edges unambiguous. Enabled-overlay side letterboxes matched the active `rgb(6,11,30)` background; harness letterbox and board background both sampled the documented fallback `rgb(11,9,18)`. |
| 16:10 | `/tmp/omarch-panic-qa-16x10-gameplay-claimed-final.png`, enabled overlay at 1200×750; `/tmp/omarch-panic-qa-mask-harness-16x10.png`, installed renderer at the same size | 1200×750 at x=0 | Actual Round 1 HUD, board, two primaries, boundary spark, player, and type remained unclipped at the default ratio. The installed-renderer capture shows the same 16% claimed strip with the portrait and scanlines ending exactly on claimed-cell boundaries; there is no unintended outer letterbox at 16:10. |
| Ultrawide | `/tmp/omarch-panic-qa-ultrawide-playing.png`, 1800×750 | 1200×750 at x=300 | Live Round 1 HUD, board, hint, player, two primaries, spark, and mask grid stayed centered and aligned; 300 px side letterboxes matched the active background. |

The mask-only correction used a temporary `/tmp` QML harness that imported the
final installed `GameController`, `GameCanvas`, `Theme`, Round 1 data, and bundled
Jason Fried portrait. It set `autoTick: false`, entered play through the existing
read-only test gate, and changed only its in-memory board to a connected 16%
claimed strip. It added no file to the plugin, did not modify production or test
hook exposure, made no network or process call from plugin code, and was
terminated immediately after both live Wayland captures.

Focus was moved from the live ultrawide gameplay viewport to another client and
back. `/tmp/omarch-panic-qa-focus-pause.png` shows the expected local `PAUSED`
surface with readable actions and cleared gameplay input. A host hide removed the
client, a new summon reopened a clean centered 1200×750 floating client, and a
second hide left no `Omarch Panic` client. The accepted direct gameplay capture
was taken before final packaging; current source, installed-source parity, and
deterministic campaign coverage are recorded separately in the Task 9 report.
