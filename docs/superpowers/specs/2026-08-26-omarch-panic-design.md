# Omarch Panic Design Specification

Date: 2026-08-26  
Status: Approved for implementation planning

## 1. Product Summary

Omarch Panic is a ten-round arcade territory-capture game celebrating the Omacom Foundation reaching $10 million in founding patron funding. It takes structural inspiration from the territory-drawing play of Gals Panic without copying its art, characters, audio, branding, or adult themes.

The game ships as an Omarchy Quattro shell plugin. A small `OP` bar widget launches a resizable 16:10 floating window on the focused monitor. The complete game runs inside the existing Omarchy shell process using QML and built-in JavaScript only.

## Playtest amendments

The first live user playtest supersedes the earlier fullscreen and pacing assumptions:

- Default presentation is a normal 1200×750 floating window, resizable down to 800×500; fullscreen is not the default.
- Player movement targets 30 logical cells per second and the renderer caches static claim geometry so movement feels fast and continuous rather than sluggish or frame-bound.
- A physically held Space key remains logically active after a successful closure. If the round does not clear, the engine immediately arms the next draw from the new claimed boundary; the player does not need to release and press Space again.
- Round 1 must already provide meaningful danger: two primary enemies, one boundary spark, an 82-second timer, 0.16 redirect rate, 0.08 trail bias, and a 0.22 speed ramp. Later rounds remain capped at two primary enemies, two sparks, and a 35% speed ramp.
- Round clear requires at least 95% claimed territory. A completed enclosure keeps the largest remaining unclaimed component, claims every smaller enclosed component, and removes primary enemies whose current cells lie inside those newly claimed components.
- The game palette binds to Omarchy's live `qs.Commons.Color` background, accent, and foreground roles so it follows the active desktop theme. If a role is unavailable, use the dark-purple Omarchy fallback `#0B0912`, `#8B5CF6`, and `#C4B5FD`.
- Each patron has one respectful English biography sentence derived from official patron and company profiles. Show it on the round intro and round-clear screens, and in a compact in-play information panel once claimed territory first reveals the portrait.

The game is English-only. It is a respectful celebration of the ten Founding Patrons. Portraits are stylized, non-sexual, recognizable monochrome likenesses derived from public reference photographs. Each round identifies its patron with a real name, X handle, and organization.

## 2. Goals

- Deliver the full ten-round game and a conclusive `$10M COMPLETE` ending.
- Make movement, drawing, release-to-retract, and re-press-to-resume feel precise.
- Match Omarchy's keyboard-first behavior and dark visual character.
- Install and remove cleanly through the Omarchy plugin system.
- Run completely offline after installation.
- Avoid external executables, package installation, network calls, telemetry, and user-file mutation.

## 3. Non-Goals

- Reproducing Gals Panic assets, audiovisual material, stage layouts, or adult content.
- Online leaderboards, accounts, analytics, multiplayer, cloud saves, or remote content.
- Mobile, touch, mouse-driven gameplay, or non-Omarchy desktop packaging.
- Automatically editing the Omarchy root menu or user keybindings.
- Persisting scores or campaign progress between shell sessions.

## 4. Omarchy Plugin Contract

The repository is one third-party Omarchy plugin with the ID `io.github.mrai.omarch-panic`. This ID is the implementation, documentation, IPC, and marketplace identifier.

`manifest.json` declares two kinds:

- `bar-widget`: a compact `OP` launcher placed in the bar's right section by default.
- `overlay`: the windowed game surface.

The widget opens the overlay through the injected shell API. The overlay also supports direct IPC invocation:

```text
omarchy-shell shell summon io.github.mrai.omarch-panic '{}'
```

The overlay entry point exposes `open(payloadJson)` and `close()`. Closing unloads active gameplay state. Reopening starts at the title screen.

The plugin contains no installer, removal hook, shell command execution, elevated action, symlink, or runtime download. The repository root contains `manifest.json`, `README.md`, `LICENSE`, and marketplace `preview.webp` in addition to source and assets.

## 5. Runtime Architecture

```text
BarWidget.qml
    └── invokes overlay
OmarchPanic.qml
    ├── GameController.qml
    ├── GameCanvas.qml
    ├── BoardEngine.js
    ├── RoundData.js
    └── bundled portrait and audio assets
```

### 5.1 Components

- `BarWidget.qml` renders the `OP` launcher and opens the overlay.
- `OmarchPanic.qml` owns the focused-monitor floating window, lifecycle, focus, and safe close behavior.
- `GameController.qml` owns the game state machine, countdown, lives, round transitions, pause flow, and audio cues.
- `BoardEngine.js` owns deterministic board state, player motion, trail creation and retraction, enemy movement, collision detection, component fill, and claimed-percentage calculation.
- `GameCanvas.qml` renders the board, portrait mask, trail, player, enemies, phosphor effects, and HUD.
- `RoundData.js` contains the immutable patron metadata and difficulty values for all ten rounds.
- `assets/portraits/` contains the ten production portrait files.
- `assets/audio/` contains original short music loops and effects.

The board engine must remain independent of visual effects so its state transitions can be tested without a rendered window.

### 5.2 Game States

```text
closed → title → round-intro → playing ⇄ paused
                         playing → round-clear → next round
                         playing → life-lost → retry round
                         playing → game-over → retry round | title | close
                         round 10 clear → ending → title | close
```

Losing focus while playing enters `paused` and clears all held-key state. `Escape` opens the pause surface while playing and closes the current secondary surface when already paused, on a round result, or on the ending screen.

## 6. Core Gameplay

### 6.1 Board Model

The playfield uses a fixed logical grid of 120 by 68 cells. It is rendered into a centered 16:10 board with integer-aligned geometry where practical. The logical grid provides deterministic collision and flood-fill behavior while retaining a deliberate pixel-arcade look.

Cells are one of:

- claimed safe area;
- unclaimed area;
- active trail;
- temporary player position.

The outer border begins claimed. The patron portrait is visible only beneath claimed cells. Unclaimed cells use the Amber Phosphor cover texture.

### 6.2 Movement and Claiming

- Arrow keys move the player along claimed boundaries while Space is not held.
- Pressing and holding Space from a claimed boundary starts an orthogonal trail into unclaimed space.
- Arrow keys extend the trail one axis at a time while Space remains held.
- Rejoining any claimed boundary closes the trail.
- After closure, the engine identifies every connected unclaimed component. The largest component remains unclaimed; every smaller enclosed component becomes claimed. A primary enemy inside a newly claimed component is captured and removed from the round.
- If Space is still physically held after closure and the round has not cleared, drawing is immediately re-armed from the new claimed boundary so the next valid arrow movement continues expansion without another Space key transition.
- The claimed percentage excludes the fixed outer border.
- Reaching at least 95% completes the round.

Immediate 180-degree reversal into the most recent trail segment is allowed only through the release-and-retract mechanic, not as a normal drawing move. This prevents ambiguous self-overlap.

### 6.3 Release, Retraction, and Resume

- Releasing Space before closure changes the player to `retracting`.
- Retraction follows the exact trail history backward at 1.5 times normal player speed.
- Each passed segment is removed from the active trail.
- Pressing Space during retraction stops the player immediately at the current interpolated grid position.
- With Space held again, the next valid arrow input resumes drawing from that point.
- Releasing Space again resumes retraction over the remaining trail.
- Returning fully to the original claimed boundary cancels the draw attempt.
- Retraction remains vulnerable: an enemy touching the player or any remaining active trail causes a hit.

The implementation must avoid teleporting between cells when a Space transition occurs mid-tick. Position interpolation is resolved to the current segment before the state changes.

### 6.4 Enemies and Collision

- Primary enemies move only in unclaimed territory and bounce or redirect at claimed boundaries.
- Boundary sparks move along claimed edges and can collide with the player.
- Later rounds introduce additional primary enemies and a trail-seeking movement bias.
- Contact between a primary enemy and the active trail, a primary enemy and the player, or a spark and the player costs one life.
- The player starts each campaign and each game-over retry with three lives.
- Losing a life restarts the current round from its initial board and timer.
- Losing the third life opens Game Over. `Retry Round` restores three lives and restarts the current round; it does not return to round one.

## 7. Difficulty and Round Order

Player speed is identical in every round. Retraction is always exactly 1.5 times player speed. Difficulty changes only through time limits and enemy behavior.

| Round | Patron | X handle | Organization | Time | Primary change |
|---:|---|---|---|---:|---|
| 1 | Jason Fried | `@jasonfried` | 37signals | 82s | Two readable primaries plus one boundary spark |
| 2 | Patrick Collison | `@patrickc` | Stripe | 80s | Redirect cadence increases |
| 3 | Drew Houston | `@drewhouston` | Dropbox | 78s | Mild trail pressure begins |
| 4 | Jack Dorsey | `@jack` | Block | 76s | Quicker combined redirects |
| 5 | Brendan Iribe | `@brendaniribe` | Sesame | 74s | Faster boundary pattern |
| 6 | Matthew Prince | `@eastdakota` | Cloudflare | 72s | Second spark joins the pattern |
| 7 | Michael Dell | `@MichaelDell` | Dell Technologies | 70s | Higher unclaimed-area pressure |
| 8 | Tobi Lütke | `@tobi` | Shopify | 68s | Stronger trail-seeking bias |
| 9 | Peter Steinberger | `@steipete` | OpenClaw | 66s | Multiple combined patterns |
| 10 | DHH | `@dhh` | Omarchy / 37signals | 65s | Final combination of all patterns |

No round contains more than two primary enemies or two boundary sparks. Later difficulty comes from readable mixed patterns, redirects, trail bias, and time pressure rather than crowding.

Within a round, primary-enemy and spark speeds increase continuously with elapsed-time pressure, capped at 35% above that round's base speed. The timer continues during drawing and retraction. At 20 seconds remaining, the HUD enters a warning state. During the final 10 seconds, one short warning tick plays each second and the existing smooth speed ramp becomes visually apparent without exceeding its cap. Speed resets when a round restarts. Enemy movement must remain readable and must not create an unavoidable collision during the first second after a restart.

## 8. Visual Design

The approved direction is **Amber Phosphor**. The approved Visual Companion layout is retained locally under `.superpowers/brainstorm/` and is not part of the distributable plugin.

### 8.1 Palette and Material

- Background: the active Omarchy `Color.background`; fallback `#0B0912`.
- Primary UI: the active Omarchy `Color.accent`; fallback `#8B5CF6`.
- Bright gameplay signal: the active Omarchy `Color.foreground`; fallback `#C4B5FD`.
- Muted rule and text colors are derived from those three live roles with sufficient contrast.
- No multicolor gradients. Glow is local, restrained, and limited to live gameplay signals.
- Unclaimed territory uses a fine industrial diagonal texture.
- Portraits are grayscale with a subtle sepia tint, increased contrast, and scanline texture.

### 8.2 Typography and HUD

All UI text uses the available Omarchy monospace stack. The HUD is code-native and contains only:

```text
R## · PATRON NAME    CLAIM ##%    TIME MM:SS    LIFE ◆◆◆
```

The top HUD is compact and separated from the board by a one-pixel amber rule. The player is bright white. Active trails, primary enemies, sparks, and claimed edges use distinct amber intensities and shapes, not color alone.

### 8.3 Screens

- **Title:** `OMARCH PANIC`, `$10M CELEBRATION GAME`, `PRESS SPACE`, and the two-line control hint.
- **Round intro:** round number, patron name, X handle, organization, one-sentence biography, and `READY` countdown.
- **Playing:** portrait reveal board, compact HUD, transient retraction label, and a compact biography panel after the first successful claim.
- **Pause:** `RESUME`, `RETRY ROUND`, `QUIT TO TITLE`, `CLOSE GAME`.
- **Round clear:** full portrait, `SECTOR ## SECURED`, name, X handle, organization, one-sentence biography, claimed percentage, and `SPACE · NEXT ROUND`.
- **Game over:** current round identity plus retry, title, and close actions.
- **Ending:** a 5×2 montage of all ten portraits with `$10M COMPLETE`, `THANK YOU, FOUNDING PATRONS`, `Ten people backed a freer, more personal future for computing.`, `May their support help Linux grow bolder, more beautiful, and more open.`, `THE NEXT DESKTOP IS OURS TO BUILD.`, the visible official URL `omarchy.org/news/2026/08/omacom-foundation-funding-hits-10m/`, and return/close actions. The URL is displayed as code-native text and does not launch a browser.

Round 1 shows contextual control hints until the first successful claim. In every round, remaining stationary on the starting boundary for five seconds shows the control hint again; movement hides it immediately.

### 8.4 Motion

- Low-amplitude phosphor pulse on title and result headings.
- Short trail burn glow following the player.
- Discrete rapid ticks during 1.5x retraction.
- A brief mask sweep when newly claimed territory is revealed.
- No full-screen shake, flashing strobe, or motion that obscures collision state.
- When the Qt runtime reports animations disabled, pulse and sweep effects are disabled while state cues remain visible.

## 9. Portrait and Audio Assets

The ten official Omacom Foundation patron images and linked X identities are research references. The distributable uses newly generated, stylistically consistent portrait assets rather than downloading or embedding X pages at runtime. Every portrait must remain recognizable and respectful.

No original Gals Panic art, music, sound, typography, or stage content is used. Audio consists of original low-key amber-terminal loops and concise effects for movement, trail creation, retraction, claim, hit, time warning, clear, and ending. Music is lower in level than collision and state feedback.

All assets are bundled and addressed by safe relative paths. Missing portrait or audio assets never trigger a network fallback.

## 10. Responsive and Monitor Behavior

- The overlay opens on the focused monitor only.
- The playfield preserves a 16:10 aspect ratio.
- Extra space becomes near-black letterbox area.
- HUD and board scale together but maintain a minimum readable type size.
- 16:9, 16:10, and ultrawide monitors are first-class verification targets.
- On a display too small for the minimum board, the game scales down uniformly without clipping controls or HUD.
- Monitor changes or focus loss during play pause the game and clear held inputs.

## 11. Failure Handling

- Invalid or absent round data returns to the title with a local error message and does not advance.
- A portrait load failure displays an amber patron-name field in place of the image.
- An audio load failure disables only that sound and never blocks gameplay.
- A render or controller initialization failure calls the overlay's safe close path and logs a concise QML warning.
- No failure path exits, restarts, or blocks the shared `omarchy-shell` process.
- Reopening after any failure constructs a fresh controller and board.

## 12. Testing and Acceptance

### 12.1 Logic Tests

- Arrow-only movement remains on claimed boundaries.
- A trail cannot self-overlap or cross claimed cells except to close.
- Releasing Space begins backward traversal at 1.5x speed.
- Pressing Space during retraction stops at the current point and resumes drawing from there.
- Multiple release/resume cycles preserve a valid trail history.
- Full retraction deletes the trail and restores the starting state.
- Enemy-to-trail, enemy-to-player, and spark-to-player collisions each cost one life exactly once.
- Flood fill retains the largest unclaimed component and removes any primary enemy enclosed inside a newly claimed component.
- Claimed percentage excludes the fixed border and clears at 95% or more.
- Losing the third life and retrying restores three lives on the same round.
- Round 10 clear reaches the ending state.
- The final-ten-second warning emits exactly one tick per second and never increases speed beyond 35%.

### 12.2 Plugin and Runtime Tests

- `omarchy plugin validate .` passes.
- The plugin appears in `omarchy plugin list --json` with both declared kinds.
- Enabling places one `OP` widget in the configured default bar section.
- Clicking `OP` and invoking IPC each open the same overlay.
- Escape, focus loss, close, disable, remove, and reopen leave no stuck overlay or held key.
- No code path executes a process, requests the network, elevates privilege, or writes outside shell-owned enablement state.

### 12.3 Visual and Gameplay QA

- Compare the implementation against the accepted phosphor-terminal concept at its native aspect ratio while treating the live Omarchy palette as an intentional user-directed adaptation.
- Inspect title, active play, retraction, round clear, pause, game over, and ending states.
- Verify all ten portraits load and remain legible under reveal masking.
- Verify code-native copy matches the approved screen inventory.
- Verify the ending thanks all ten patrons, includes the Linux message and exact official URL, and never opens the browser.
- Check keyboard gameplay across 16:9, 16:10, and ultrawide layouts.
- Complete all ten rounds with deterministic debug settings, then complete representative rounds at production difficulty.
- Confirm the final build contains no temporary QA artifacts.

The feature is complete when the full campaign, plugin validation, focused logic tests, responsive visual comparison, and core keyboard interaction checks pass with no blocking defects.

## 13. Marketplace Package

The public repository must contain:

- valid schema-version-1 `manifest.json`;
- README with install, launch, controls, update, and removal commands;
- a license covering code and original generated assets;
- a root marketplace preview image;
- no symlinks or generated caches;
- category `Other` with the `quickshell` and `bar` tags.

Publishing the repository or submitting it to the marketplace is a separate external action and requires explicit user authorization after the local package is complete.
