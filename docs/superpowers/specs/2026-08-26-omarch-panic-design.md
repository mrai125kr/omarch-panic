# Omarch Panic Design Specification

Date: 2026-08-26  
Status: Approved Gals Panic-style revision; awaiting user spec review

## 1. Product Summary

Omarch Panic is a ten-round arcade territory-capture game celebrating the Omacom Foundation reaching $10 million in founding patron funding. It takes structural inspiration from the territory-drawing play of Gals Panic without copying its art, characters, audio, branding, or adult themes.

The game ships as an Omarchy Quattro shell plugin. A small `OP` bar widget launches a resizable 16:10 floating window on the focused monitor. The complete game runs inside the existing Omarchy shell process using QML and built-in JavaScript only.

## Playtest amendments

The first live user playtest supersedes the earlier fullscreen and pacing assumptions:

- Default presentation is a normal 1200×750 floating window, resizable down to 800×500; fullscreen is not the default.
- Player movement targets 30 logical cells per second and the renderer caches static claim geometry so movement feels fast and continuous rather than sluggish or frame-bound.
- A physically held Space key remains logically active after a successful closure. If the round does not clear, the engine immediately arms the next draw from the new claimed boundary; the player does not need to release and press Space again.
- The gameplay rule set follows the Gals Panic S family rather than a custom Qix hybrid: one large stage boss, several smaller unclaimed-area enemies, stage-specific boss attacks, capture-activated items, three lives, a round timer, and an 80% clear target.
- A completed enclosure keeps the unclaimed component containing the persistent boss, claims every other enclosed component, and removes minor enemies caught inside newly claimed territory. A deterministic largest-component fallback applies only when no valid boss component exists.
- The game palette binds to Omarchy's live `qs.Commons.Color` background, accent, and foreground roles so it follows the active desktop theme. If a role is unavailable, use the dark-purple Omarchy fallback `#0B0912`, `#8B5CF6`, and `#C4B5FD`.
- Each patron has one respectful English biography sentence derived from official patron and company profiles. Show it on the round intro and round-clear screens, and in a compact in-play information panel once claimed territory first reveals the portrait.

## Gals Panic S rule baseline

The second live playtest replaces the earlier custom pressure system. Omarch Panic follows the recognizable Gals Panic S round structure instead of combining independent Qix mechanics:

- each stage contains one large boss and several smaller enemies inside the unclaimed playfield;
- the boss moves freely, attacks with a stage-specific pattern, and becomes confined to a smaller active region as the player claims territory;
- smaller enemies complicate cuts and are removed when enclosed inside newly claimed territory;
- useful items periodically appear in the unclaimed field and activate when their cells are captured;
- touching an enemy or hostile attack, or allowing one to touch the unfinished line, costs one life;
- the player starts with three lives and must reveal at least 80% before time expires;
- later rounds raise enemy speed, count, and attack complexity while preserving the same core rules.

Qix-only Fuse, Sparx, Super Sparx, and custom opening/pressure/panic phases are not part of this rule set and must not be added.

Reference material:

- Gals Panic arcade overview: https://www.arcade-museum.com/Videogame/gals-panic
- Gals Panic S Extra Edition overview: https://www.honestgamers.com/14677/arcade/gals-panic-s-extra-edition/review.html
- Gals Panic 3 overview and attack examples: https://www.mobygames.com/game/68419/gals-panic-3/

A held Space key is an input intent, not a forced board mode. The intent survives ordinary closures. While Space remains held, the player can continue along a claimed boundary and automatically begins another cut upon entering an unclaimed cell. Only a physical Space release, life loss, pause, focus loss, round transition, or close clears that intent.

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
- Pressing and holding Space records persistent draw intent; it does not force the player into drawing mode while the player remains on a claimed boundary.
- With Space held, claimed-boundary movement remains valid. Moving from a claimed boundary into an unclaimed cell automatically starts an orthogonal trail.
- Arrow keys extend the trail one axis at a time while Space remains held.
- Rejoining any claimed boundary closes the trail.
- After closure, the engine identifies every connected unclaimed component. The component containing the persistent boss remains unclaimed; every other enclosed component becomes claimed. Minor enemies inside newly claimed components are captured and removed from the round. A deterministic largest-component fallback is used only if no valid boss component exists.
- If Space is still physically held after closure and the round has not cleared, the board returns to boundary mode without clearing draw intent. The same held arrow continues on the next fixed step when legal; if it points into a blocked claimed interior, changing only the arrow direction is sufficient to continue. Space never needs to be pressed again.
- The claimed percentage excludes the fixed outer border.
- Reaching at least 80% completes the round. Reaching 100% is an optional perfect-clear result, not a requirement.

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

- Every boss and minor enemy remains inside connected unclaimed territory. None may cross a claimed cell, active trail, or board edge.
- Each round has one persistent boss. It moves continuously at non-axis-aligned headings, reflects from claimed geometry, and periodically chooses a deterministic new diagonal or curved heading so it roams throughout its available component instead of repeating a short horizontal or vertical path.
- Minor roamers also move through unclaimed territory with independent diagonal headings. A minor caught inside newly claimed territory is removed immediately; the boss is never removed by an ordinary enclosure.
- The boss uses the round's Gals Panic-style attack profile: aimed shots, radial or cross-shaped bursts, limited homing shots, slowing hazards, or minor-enemy spawning. Attack animations and sounds visibly announce the selected profile before it becomes dangerous.
- Hostile attacks may cross claimed and unclaimed territory. They disappear when their stage-defined lifetime ends, when they leave the playfield, or when the round restarts.
- A projectile, the boss, or a minor enemy touching the player costs exactly one life. Any of them touching any active-trail segment also costs exactly one life.
- A hit consumes the complete hazard event, enters the existing life-lost state, and cannot deduct another life during the restart transition.
- The player starts each campaign and each game-over retry with three lives.
- Losing a life restarts the current round from its initial board and timer.
- Losing the third life opens Game Over. `Retry Round` restores three lives and restarts the current round; it does not return to round one.

### 6.5 Capture items

- Items appear at deterministic stage intervals in currently unclaimed cells and are collected by enclosing their cells.
- Gals Panic-style helpful effects are `TIME +10`, temporary `ENEMY SLOW`, temporary `ENEMY FREEZE`, and temporary `PLAYER SPEED`.
- Only one item is visible at a time. An uncollected item expires locally and never blocks a closure.
- Effects use visible HUD timers, expire on schedule, and reset on life loss or round transition.
- The item system adds the source game's risk-versus-reward choice without introducing another input button or a bomb inventory.

## 7. Difficulty and Round Order

Player speed is identical in every round except while the temporary speed item is active. Retraction is always exactly 1.5 times the current player speed. Every round starts with 180 seconds, matching the original Gals Panic three-minute round structure; captured time items can add ten seconds. Difficulty rises through boss behavior, minor-enemy count, and attack complexity rather than a custom clear threshold or hidden phase modifier.

| Round | Patron | Minor enemies | Gals Panic-style boss profile |
|---:|---|---:|---|
| 1 | Jason Fried | 2 | Bouncing boss with slow aimed shots |
| 2 | Patrick Collison | 2 | Shallow spread shots |
| 3 | Drew Houston | 2 | Cross-shaped burst |
| 4 | Jack Dorsey | 3 | Slow limited-homing shot |
| 5 | Brendan Iribe | 3 | Alternating spread and slowing hazard |
| 6 | Matthew Prince | 3 | X-shaped burst |
| 7 | Michael Dell | 3 | Aimed shots plus minor-enemy spawn |
| 8 | Tobi Lütke | 4 | Cross and aimed-shot rotation |
| 9 | Peter Steinberger | 4 | X burst and limited-homing rotation |
| 10 | DHH | 4 | Rotation of the established stage attacks |

Round 1 already contains the complete rule set at readable values. Subsequent rounds use the source series' progression model: faster roaming, more minor enemies, and broader boss repertoires. The last rounds combine previously learned attacks but do not introduce an unrelated ruleset. The HUD warns at 20 seconds remaining and emits one tick per second during the final ten seconds. All movement, spawn, item, and attack schedules remain deterministic for reproducible testing.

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

The top HUD is compact and separated from the board by a one-pixel amber rule. Active trails, the boss, minor enemies, projectiles, items, and claimed edges use distinct theme-derived intensities and shapes, not color alone.

The in-game player marker is a circular pixel-avatar crop of DHH's approved stylized portrait, not the plugin launcher icon. Its logical collision footprint remains one cell, while its visible face is approximately two cells across so it stays recognizable. A bright outline preserves contrast over both claimed portrait art and the unclaimed cover; drawing and retraction use distinct outline pulses without changing the collision footprint. The bar launcher remains the existing `OP` mark.

### 8.3 Screens

- **Title:** `OMARCH PANIC`, `$10M CELEBRATION GAME`, `PRESS SPACE`, and the two-line control hint.
- **Round intro:** round number, patron name, X handle, organization, one-sentence biography, and `READY` countdown.
- **Playing:** portrait reveal board, compact HUD, transient retraction label, and a compact biography panel after the first successful claim.
- **Pause:** `RESUME`, `RETRY ROUND`, `QUIT TO TITLE`, `CLOSE GAME`.
- **Round clear:** full portrait, `SECTOR ## SECURED`, name, X handle, organization, one-sentence biography, and `SPACE · NEXT ROUND`. Do not repeat `CLAIM 80%` or any claimed-percentage result on this screen.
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
- A boss, minor enemy, or projectile touching the player or active trail costs one life exactly once.
- Flood fill retains the boss-containing unclaimed component and removes minor enemies enclosed inside newly claimed components; the deterministic largest-component fallback is covered separately.
- Boss and minor-enemy movement supports diagonal headings, remains inside unclaimed territory under large fixed-step catch-up, and cannot tunnel through claimed cells or trails.
- Every boss profile obeys its announced attack, movement, collision, and lifetime contract.
- Item spawn, capture activation, expiration, and effect reset are deterministic.
- Holding Space across a closure preserves draw intent, allows claimed-boundary travel, and starts the next trail on entry into an unclaimed cell without a new Space press or key-repeat event.
- A blocked post-closure direction does not clear draw intent; changing only the arrow direction continues play.
- Claimed percentage excludes the fixed border and clears at 80% or more; 100% records an optional perfect clear.
- Losing the third life and retrying restores three lives on the same round.
- Round 10 clear reaches the ending state.
- The final-ten-second warning emits exactly one tick per second.
- The round-clear screen omits claimed-percentage result text while the live HUD retains `CLAIM ##%`.
- The DHH player avatar renders larger than its one-cell collision footprint without obscuring trail or hazard state.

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
