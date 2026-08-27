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
- `/tmp/omarch-panic-task6-production-frame-current.png` — installed 1200×750 Round 1 with DHH, boss, both minors, projectile, and HUD
- `/tmp/omarch-panic-task6-production-trail-frame.png` — accepted installed 1200×750 release frame with DHH following the active trail; source for the revised `preview.webp`
- `/tmp/omarch-panic-task6-auto-intro-fixed.png` — installed automatic-intro and elapsed-clock regression capture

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
| Player / trail / enemy hierarchy | A small readable player marker, bright solid trail, and clearly separated hazards. | DHH's circular portrait follows the logical player at the live trail head. One double-ring boss, smaller polygonal minors, and contrasting boss projectiles remain visually distinct. | The two-cell DHH marker stays readable without hiding the trail behind it. Boss, minor, and projectile geometry now communicates the shipped Gals Panic rules directly. |
| Motion / retraction feedback | Restrained phosphor glow and a prominent retraction status strip. | Title and result headings pulse at low amplitude; active trail has local glow; retraction increases glow and displays `SPACE RELEASED · RETRACTING ×1.5`. Retraction remains exactly 1.5× normal player distance, and re-pressing Space resumes from the current tail. Claimed/unclaimed spans and boundaries are cached per board topology, and the player is interpolated between valid logical cells for render-only smoothness. | The static screenshot cannot show pulse cadence. No shake, strobe, or collision-obscuring motion was introduced. Held-Space continuation after a non-clearing closure is an intentional user-directed behavior addition and does not change the visual hierarchy. |

## Result

No material visual mismatch remains in the captured title and active-play
viewports. Three intentional, user-directed deviations remain: the centered
1200×750 floating window replaces the concept's fullscreen presentation, the
live active-theme palette with a contrast-checked purple fallback replaces locked
amber, and the Gals Panic boss/minor/projectile hierarchy replaces the earlier
primary-enemy and boundary-hazard presentation. Gameplay follows the final 80%
clear goal, boss-containing area retention, minor and item capture, and held-Space
claim chaining; these do not introduce a visual fidelity mismatch.

## Final responsive QA

The final enabled plugin was inspected live on the 1920×1080 Omarchy desktop
using three resizable viewport classes. The same game root calculation used by
the shipped overlay produced these captures:

| Viewport class | Live window evidence | Centered 16:10 game root | Result |
|---|---|---|---|
| 16:9 | `/tmp/omarch-panic-qa-16x9-gameplay-claimed.png`, enabled overlay at 1280×720; `/tmp/omarch-panic-qa-mask-harness-16x9.png`, installed renderer at the same size | 1152×720 at x=64 | Round 1 HUD, board, player marker, and minimum type remained readable and unclipped. The enabled overlay records a successful 2% top-left claim. The installed-renderer capture expands the same claim-mask path to 16%, making Jason Fried's bundled portrait, horizontal scanlines, and cell-aligned mask edges unambiguous. Enabled-overlay side letterboxes matched the active `rgb(6,11,30)` background; harness letterbox and board background both sampled the documented fallback `rgb(11,9,18)`. |
| 16:10 | `/tmp/omarch-panic-task6-production-trail-frame.png`, enabled installed overlay at 1200×750; `/tmp/omarch-panic-qa-mask-harness-16x10.png`, installed renderer at the same size | 1200×750 at x=0 | The final overlay simultaneously shows the live HUD, DHH at the active trail head, boss, both minors, and boss projectiles without clipping. The installed-renderer capture shows the same mask path with portrait and scanlines ending exactly on claimed-cell boundaries; there is no unintended outer letterbox at 16:10. |
| Ultrawide | `/tmp/omarch-panic-qa-ultrawide-playing.png`, 1800×750 | 1200×750 at x=300 | Live Round 1 HUD, board, hint, player, and mask grid stayed centered and aligned; 300 px side letterboxes matched the active background. |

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
deterministic campaign coverage are superseded by the final Task 6 evidence below.

## Gals Panic rules revision release QA

The final working tree was installed at
`~/.config/omarchy/plugins/io.github.mrai.omarch-panic`, rescanned, enabled, and
loaded by a restarted Omarchy shell. Repository and installed runtime manifests
excluded `.git`, `.superpowers`, `docs`, `tests`, and task reports. Both contained
39 files and produced no `diff`. Both sorted manifests hashed to
`11a921cc25eded158e79d3b7294c6568f5c48a7524ab212c9ac7947806a17fc4`.

Final automated commands and results:

- `QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests -import . -o -,txt` — 120 passed, 0 failed, 0 skipped.
- `/usr/lib/qt6/bin/qmllint -I /usr/share/omarchy/shell BarWidget.qml OmarchPanic.qml src/*.qml` — exit 0; only the documented dynamic `qs.Ui`, `qs.Commons`, `BarWidget`, `WidgetButton`, and grouped-property resolution warnings remained.
- `omarchy plugin validate .` — exit 0.
- `git diff --check` — exit 0.

The installed production window measured exactly 1200×750 at `[360,180]` on the
1920×1080 desktop and remained floating. One Space press started Round 1; the
automatic intro completed without another press, and the capture after roughly
six seconds of play showed `TIME 02:54`, confirming that hidden/title time was
not charged to the round. A short, scoped held-Space/right-arrow input produced
`/tmp/omarch-panic-task6-production-trail-frame.png`: DHH visibly follows the
logical trail head without covering the trail, while the boss, both minors,
projectiles, and live HUD are simultaneously visible. This clearer, current
production frame replaced `preview.webp`.

Complex gameplay sequences were exercised through the installed controller and
engine's deterministic, non-production test gate instead of long desktop-wide
key injection. Coverage verified one uninterrupted held-Space signal through two
closures, direction-only recovery from a blocked claimed edge, diagonal boss and
minor motion constrained to unclaimed cells, captured-minor removal with the
boss component retained, a projectile-to-trail hit deducting exactly one life,
all four named item captures and their timed movement effects, the exact 80%
clear threshold, and omission of a `CLAIMED ##%` result line. Focus/monitor pause
tests cleared all held inputs. Direct installed host checks additionally verified
native close, reopen, and host hide, leaving no `Omarch Panic` client after each
close path.

The direct production check intentionally limited synthetic input to the focused
Omarch Panic window and one short trail. The multi-closure, forced-collision,
item-expiry, and focus-loss cases used deterministic installed test hooks because
long-running input automation could interfere with the active desktop session;
no visual or interaction outcome is claimed beyond that evidence.

## HEAD 1b856559 verification follow-up

Fresh verification at 2026-08-26 19:53 KST used commit
`1b8565599cec15c88c45771be04eeda48cd81589`.

- The repository offscreen suite passed 127 tests with 0 failed, 0 skipped, and
  0 blacklisted. The exact installed-source suite independently passed the same
  127 tests with 0 failed, 0 skipped, and 0 blacklisted.
- `qmllint` exited 0 with only the previously documented dynamic shell import
  and unresolved shell-type warnings. `omarchy plugin validate .` and
  `git diff --check` both exited 0.
- The working tree was recopied to the user plugin directory excluding only
  worktree metadata, then rescanned and enabled. Runtime parity contained 39
  files on each side with no sorted checksum diff; both manifest hashes were
  `075a3b34edeabfdc0f36b425252fc9697aa7957448310074b022083d0f19aa6d`.
  A full `omarchy restart shell` then completed successfully.
- The user's current observation that movement remained visibly choppy arrived
  after the exact files had been copied, rescanned, enabled, and summoned, but
  before that full shell restart. Post-restart live input was stopped to avoid
  conflating stale-instance and current-instance evidence.
- Source inspection confirms the playing controller requests a full cooperative
  Canvas repaint on every nominal 16 ms tick: each playing `advance()` emits
  `frameChanged`, the canvas connection calls `requestPaint`, and `onPaint`
  clears and redraws the full canvas. Qt may coalesce these requests, so this is
  a repaint-request cadence rather than proof of delivered 60 fps.
- A deterministic replay of the exact fixed-step accumulator and presentation
  interpolation under ideal 16 ms callbacks produced a 0.460-cell first delta
  followed by 0.480-cell deltas, with no plateau or backward step across 60
  callbacks. This does not reproduce uneven avatar coordinates in isolation;
  missed or coalesced full-canvas frames remain consistent with the reported
  live symptom.

The post-restart automatic intro, `TIME 02:54` timing, held-Space chaining,
direction changes, avatar/trail smoothness, and pause/close/reopen scenarios were
not re-claimed in this follow-up because live input was explicitly stopped after
the choppiness report. The reported smooth-motion acceptance criterion therefore
remains unresolved for this exact restarted instance.

## Task 6C final installed live verification

Fresh verification at 2026-08-26 20:09 KST used runtime commit
`c4a94e58929fe22da06ca2977441c51f52b58f53`.

- The full repository offscreen suite passed 131 tests with 0 failed, 0 skipped,
  and 0 blacklisted. `qmllint` exited 0 with only the already documented dynamic
  shell-import/type-resolution warnings. `omarchy plugin validate .` and
  `git diff --check` both exited 0.
- The repository runtime replaced
  `~/.config/omarchy/plugins/io.github.mrai.omarch-panic`, after which the shell
  plugin registry was rescanned and the plugin enabled. Repository and installed
  sorted SHA-256 manifests each contained 39 files, produced a zero-byte diff,
  and both hashed to
  `ab04895a0c6fbabe0082fd05b4e9fba6e0c75ecc0a6b5a4f7354757c250a4ef4`.
- A required full `omarchy restart shell` replaced Quickshell PID 13428 with PID
  14697 before the overlay was summoned. The live client then measured 1200×750
  at `[360,180]`, was floating, and was the focused window.
- `/tmp/omarch-panic-task6c-smoothness-accepted.mp4` is a 1200×750 H.264,
  60 fps, 6.733618-second game-region capture containing 404 frames. The game was
  temporarily moved to an otherwise empty workspace, so the fixed recording
  region contains only the game surface and wallpaper visible through its
  transparency; it does not capture unrelated windows or desktop content.
- One Space press entered the intro, which advanced automatically into play
  without another press. The clip shows `TIME 03:00` on entry and the expected
  countdown through `02:56`. A continuously held Space input then drew right,
  turned up and left using arrows, closed a 3% region, travelled along the new
  boundary, and began a second cut before Space was released.
- Live playback and a dense every-three-frame (50 ms) inspection of frames
  150–207 show the DHH avatar and fractional trail endpoint advancing at every
  sample, including through the right-to-up turn, with no recurring stopped-frame
  then jump cadence. GPU Screen Recorder reported 60–61 update and damage fps
  throughout the accepted clip.
- The boss and both minor enemies remain visually distinct and change position
  during the clip. After the 3% closure, the claimed portrait, scanlines, and
  cell-aligned topology remain fixed while the avatar, trail, boss, and minors
  continue moving. `/tmp/omarch-panic-task6c-live-projectile.png` additionally
  records the live aimed projectile with the boss and both minors present.

The overlay was hidden after QA, leaving zero `Omarch Panic` clients, and the
desktop was returned to workspace 1. Task 6C's live smooth-motion acceptance
criterion is resolved for the exact restarted installed runtime; no blocker
remains.

## Final attack-communication verification

Fresh verification at 2026-08-26 20:34 KST used runtime commit
`edecd4d04351ae3f43f0541eda6c4a4d2a6095ee`.

- The complete offscreen suite passed 146 tests with 0 failed, 0 skipped, and
  0 blacklisted. `qmllint` exited 0 with only the documented dynamic shell
  import/type-resolution warnings; plugin validation and `git diff --check`
  also exited 0.
- The exact repository runtime replaced the installed user plugin. Stale copied
  `docs` and `tests` directories in the installed tree were removed; their
  canonical copies remain in this repository. Repository and installed runtime
  manifests each contained 39 files, produced no checksum diff, and both hashed
  to `6795fca96a6b2f44181f7606e8f942b8d40c19de69f9ce5a67360f219fa5c235`.
- A full shell restart replaced Quickshell PID 14697 with PID 27767 before the
  final summon. The window remained focused, floating, 1200×750, and positioned
  at `[360,180]`.
- `/tmp/omarch-panic-final-telegraph-fresh.png` captures the installed 650 ms
  pre-danger `AIMED` cue at the lower boundary: the dashed boss-to-target line,
  reticle, and English label remain entirely inside the playfield. The HUD shows
  `TIME 02:57` after automatic intro, confirming the active clock baseline.
- Automated integration coverage confirms that mixed rounds preserve individual
  `cross`, `aimed`, `x`, `homing`, `spread`, and `slow-field` shot identities;
  Round 5 alternates spread then slow field; and temporary effect countdowns
  occupy the dedicated band above the playfield at both tested window sizes.

The overlay was hidden after the capture and zero `Omarch Panic` clients remain.

## Exact contour navigation verification

Fresh verification at 2026-08-26 22:27 KST used source commit
`a3aaff9c6a013ac4e58ee8646e7fef3343158a1d`.

- The repository offscreen suite passed 174 tests with 0 failed, 0 skipped,
  and 0 blacklisted. This includes the exhaustive 16 two-by-two vertex masks
  and all 512 framed three-by-three masks. It also proves that the canvas
  boundary-segment array equals the engine contour segment array element for
  element. A production-only search found zero obsolete projected-cell
  navigation symbols.
- `/usr/lib/qt6/bin/qmllint -I /usr/share/omarchy/shell BarWidget.qml
  OmarchPanic.qml src/*.qml` exited 0. Its 14 warnings are limited to the
  documented dynamic Omarchy shell environment: 5 import, 2 unresolved-type,
  6 unqualified/grouped-property, and 1 resulting `BarWidget` inheritance-cycle
  warning. `omarchy plugin validate .` and the pre-install `git diff --check`
  both exited 0.
- The verified source tree was synchronized with `rsync -a --delete`, excluding
  `.git`, `.superpowers`, `docs`, and `tests`, into
  `~/.config/omarchy/plugins/io.github.mrai.omarch-panic/`. Repository and
  installed-runtime sorted SHA-256 manifests each contained 40 files, their
  diff was zero bytes, and both manifest files hashed to
  `8b1dd482e60bae8e01c920bdb4d6d80d31aad871f1fe7e8a8b3a5c3dd5f4dd67`.
  A second full suite loaded the installed `src` tree through a temporary test
  directory and independently passed the same 174 tests with no failures.
- A safe isolated Quickshell process, using the installed `GameController` and
  `GameCanvas` with the existing non-production `autoTick: false` test gate,
  loaded and rendered offscreen. It advanced 60 16 ms frames of held-Space
  movement and exited 0 with `state=playing`, `mode=drawing`, fractional
  presentation position `(29.300, 34.500)`, and a 29-cell trail. It did not
  attach to, control, restart, or expose the locked desktop session.
- Deterministic installed-runtime coverage exercised the two-sided concave
  segment walk, diagonal checkerboard point contact without cycle crossover,
  narrow one-cell local mask arrangements and alternating contour turns,
  partial and repeated release/repress during outward motion, complete long
  retraction to the exact origin, closure rebinding from all four directions,
  and one uninterrupted held-Space signal through closure, boundary travel,
  and a second cut. Every asserted position stayed on the canonical contour;
  the closure tests reject claimed-interior entry and leave no active trail
  stranded.
- Smooth-motion evidence is deterministic rather than desktop-video evidence:
  60 consecutive 16 ms callbacks emitted 60 frames and, after initial
  interpolation warm-up, every sampled presentation coordinate advanced with
  no plateau. All 11 installed WAV assets decoded fully with `ffmpeg`; `ffprobe`
  reported mono 44.1 kHz PCM S16LE for each. `AudioBus` also passed its
  quiet-volume (`<= 0.08`) and movement-throttle (`>= 120 ms`) test. Audible
  playback was not claimed because the isolated runner had no PipeWire device.

The required live-session restart and direct desktop adversarial pass could not
be completed while this evidence was recorded. `omarchy restart shell` refused
with `Refusing to restart Omarchy shell while the session is locked`, and shell
lock IPC reported `secure: true`. The safety guard was not bypassed. Therefore
the exact installed files and isolated rendering are verified, but no claim is
made that the locked desktop created both reported notch shapes, corridors, or
the full live held-input sequence after a fresh process restart. A single real
restart and direct live pass remain required after the session is naturally
unlocked.

## Same-round life resume and frame-delivery correction

Fresh correction verification at 2026-08-27 07:40 KST used source commit
`efc3c1397a2ffdfeca16e1e713f1902427e8779a`.

- The unlocked pre-correction live follow-up restarted Quickshell from PID
  47486 to 100694 and reproduced both user reports. A controlled death changed
  from the same drawing board to a new `round-intro` board after 600 ms,
  resetting the timer and position. The 1200x750 60 fps capture
  `/tmp/omarch-panic-task6-live-adversarial.mp4` contained 59 identical-frame
  transitions in 1,680 active-play transitions; its longest movement plateau
  held five identical frames for about 66.7 ms. The monitor was 60.030 Hz with
  VRR off. The live HUD still read `CLAIM 24%` in that evidence.
- The correction keeps the exact board, stage, revealed cells, ratio, ordinary
  hit timer, enemy state, items, and effects after a non-final life loss. It
  removes only an unfinished trail and returns the player to that cut's saved
  exact contour origin. The 600 ms loss beat now resumes directly into play.
  Immediate projectiles and the current telegraph are consumed; one second of
  direct-contact grace allows enemies and projectiles to keep simulating while
  a newly drawn trail remains vulnerable. A non-final timeout preserves round
  progress but refills the clock and resets warning/speed pressure, avoiding a
  chained loss at zero seconds.
- Production elapsed time now prefers `ElapsedTimer.restartNs() / 1e6` instead
  of discarding fractional milliseconds through `restartMs()`. Both Canvas
  layers request `Canvas.Threaded`, moving raster graphics commands from the
  cooperative application render path to private rendering threads. The live
  metric is now `REVEALED ##%`; result screens still omit a percentage.
- The complete offscreen suite passed 185 tests with 0 failed, 0 skipped, and
  0 blacklisted. New coverage includes exact active-cut cancellation, preserved
  board/stage identity, moving-hazard simulation through grace, projectile
  progress and expiry, active-trail damage during grace, timeout refill without
  chained life loss, last-life timeout, nanosecond clock selection, threaded
  Canvas properties, and the REVEALED copy contract.
- `qmllint` exited 0 with only the 14 previously documented dynamic shell
  import/type warnings. `omarchy plugin validate .`, `git diff --check`, and
  the focused BoardEngine, GalsPanicEngine, GameController, GameCanvas, and
  Campaign suites all exited 0. Independent correction review approved both
  lifecycle fixes after its two Important findings were resolved.

The session naturally relocked before the corrected runtime could be
synchronized or exercised in the real desktop. Lock IPC currently reports
`locked: true`, `sessionLocked: true`, and `secure: true`. No installed files
were replaced, no shell restart was attempted, and the lock was not bypassed.
The remaining completion gate is one naturally unlocked synchronization,
fresh-shell direct life-resume and long-motion pass, 60 fps plateau analysis,
then final installed checksum parity and branch integration.

## Final unlocked installed-runtime acceptance

Fresh final verification at 2026-08-27 14:21–14:36 KST used source commit
`9b1265f25a32acb95b494b8680d536e828db6af3`.

- Lock IPC was checked before every installed-runtime mutation and reported
  `locked=false`, `sessionLocked=false`, and `secure=false`. The verified
  runtime was synchronized with the established `.git`, `.superpowers`,
  `docs`, and `tests` exclusions. Repository and installed manifests each
  contained 40 files, had an empty diff, and both manifest files hashed to
  `437c19930281ffac1fc6e5729397278a509460becbf1d14a32bd6a858d5917d9`.
  A full shell restart then replaced Quickshell PID 100694 with PID 129898.
- The fresh full offscreen suite passed 185 tests with 0 failed, 0 skipped,
  and 0 blacklisted in 3024 ms. `qmllint` exited 0 with the same 14 dynamic
  Omarchy-shell warnings; `omarchy plugin validate .` and `git diff --check`
  both exited 0.
- `/tmp/omarch-panic-final-smoothness-20260827.mp4` is a 1200×750, 60 fps,
  9.266655-second H.264 production-window capture with 556 frames and SHA-256
  `9e40347e0595167efea2046ef90799b813ba961fa152378ae0a3da37bf3e8f35`.
  A continuously held Space/right input drew a long fractional trail. A live
  hostile contact entered the 600 ms loss beat, reduced the life count once,
  removed the unfinished trail, returned DHH to the exact saved contour
  origin, and resumed the same Round 1 board without a round intro or timer
  reset. The uninterrupted pre-hit movement interval contained 110 decoded
  frame transitions and zero pixel-identical transitions. The only 3- and
  4-frame identical runs in the selected 0–150 interval occurred after motion
  had stopped for the loss transition, not during legal movement.
- `/tmp/omarch-panic-final-contour-20260827.mp4` is a 1200×750, 60 fps,
  6.333329-second outer-contour capture with 380 frames and SHA-256
  `834d36a4f3f24d27e897360bd3d7c14a356b5579a2548957ed5da939df984a96`.
  Its three uninterrupted down/up/down movement intervals contained 65, 135,
  and 60 transitions respectively, with zero identical transitions in every
  interval. Duplicate frames occurred only after the player reached an
  endpoint and input had stopped.
- A fresh held-Space right/up/left enclosure produced the production screenshot
  `/tmp/omarch-panic-final-small-claim.png` with `REVEALED 7%` and a concave
  inner corner. `/tmp/omarch-panic-final-notch-20260827.mp4` records DHH
  traversing the rebuilt inner vertical edge, bottom edge, outer edge, and top
  edge without entering the revealed interior or becoming stranded. Its four
  active movement intervals contained 70, 45, 78, and 24 transitions, all with
  zero identical transitions. The 392-frame clip hashes to
  `b35790aa1bb3d25de535a658df5c6563d30cfebe7c1e185f6eb2c3023f0f59b2`.
- At the reported concave-corner shape, right and down were adversarially held
  while the DHH marker remained at the same corner in
  `/tmp/omarch-panic-final-corner-before.png` and
  `/tmp/omarch-panic-final-corner-blocked.png`; neither input entered the
  revealed rectangle. A real non-final hit occurred between those frames and
  preserved `REVEALED 7%`, the current timer (1:47 to 1:46), and the exact
  corner origin while reducing the life count once. Up then moved DHH out on
  the legal vertical contour (`/tmp/omarch-panic-final-corner-up.png`), and a
  down/left sequence exited along the legal horizontal contour
  (`/tmp/omarch-panic-final-corner-left.png`).
- Timeout behavior was exercised in a temporary visible Wayland QA surface
  importing the exact installed `GameController` and `BoardEngine` through the
  existing `autoTick: false` gate. The surface and log reported
  `TIMEOUT RESUME · PASS`: `life-lost → playing`, lives 3 to 2, identical board
  and stage object identities, identical revealed ratio and marker cell, and
  both immediate refill and resumed time equal to 180.000 seconds. Evidence is
  `/tmp/omarch-panic-final-timeout-qa.png` (SHA-256
  `5a6bf5be43eeea9c2d248cab1f00e65369792f1cdd70c021b22bd34b4f23cbfa`).
  The harness existed only under `/tmp` and did not modify production or
  installed files.
- The generated 7% shape, production corner checks, exhaustive installed code
  path coverage for all 16 local vertex masks and 512 framed three-by-three
  masks, and the existing release/repress/retraction matrices jointly cover
  claimed-interior rejection, concave notches, checkerboard contacts,
  one-cell corridors, alternating turns, and held-Space continuity. The prior
  recurring 3–5 identical-frame movement plateaus did not recur in any selected
  uninterrupted legal-motion interval.

Both the production overlay and temporary QA surface were closed after the
pass. Hyprland reported zero `Omarch Panic` clients, and lock IPC still reported
an unlocked, non-secure session. No live defect remained to correct.

## Final review correction

The final whole-branch review found one non-live state-notification defect:
ordinary life loss replaced `stage.projectiles` with a new JavaScript array,
while the QML `GameController.projectiles` binding could retain the old array
because the stage object identity did not change. A focused regression first
failed with 45 passed and 1 failed, proving that the controller exposed the
stale array after life loss. `consumeImmediateAttack` now clears the existing
array in place, preserving the QML-visible identity. The focused controller
suite then passed 46/46 and the engine suite passed 37/37.

Fresh post-correction verification passed all 185 tests with 0 failed, 0
skipped, and 0 blacklisted in 2976 ms. `qmllint` exited 0 with the same 14
documented dynamic Omarchy-shell warnings; plugin validation and
`git diff --check` also exited 0. This state-only correction does not invalidate
the installed contour, death-resume, timeout, or 60 fps movement evidence
above; the corrected runtime is re-synchronized from integrated `main` before
final checksum acceptance.

## Integrated-main installation acceptance

The corrected branch passed focused re-review with `APPROVE` and was
fast-forwarded into `main` at
`8e57aafaac6a3fa6a45d4e6b5661827c6ef72985`. Fresh verification from the
integrated tree passed all 185 tests with 0 failures in 3036 ms; `qmllint`
exited 0 with the same 14 documented warnings, and plugin validation plus
`git diff --check` exited 0.

Lock IPC was checked immediately before the final installed-runtime mutation
and reported `locked=false`, `sessionLocked=false`, and `secure=false`. The
runtime was synchronized with `.git`, `.superpowers`, `.worktrees`, `docs`,
and `tests` excluded, then a full shell restart replaced Quickshell PID 135895
with PID 137249. The session remained naturally unlocked after restart.
Repository and installed manifests each contain exactly 40 runtime files,
their byte diff is empty, and both sorted manifests have SHA-256
`7b1d6428fed96e8ca165ca21c331babcac3b28bb10d6486124e6daec8742c144`.
The installed plugin also passes `omarchy plugin validate`.
