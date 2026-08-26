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
- Round 1 must already provide meaningful danger: one persistent boss, two capturable minor roamers, one boundary Sparx, a slow telegraphed aimed shot, and an 82-second timer. Later rounds remain capped at one boss, three minor roamers, two Sparx, five active projectiles, and a 35% movement-speed ramp.
- Round clear requires at least 95% claimed territory. A completed enclosure keeps the unclaimed component containing the persistent boss, claims every other enclosed component, and removes minor enemies caught inside newly claimed territory. A deterministic largest-component fallback applies only when no valid boss component exists.
- The game palette binds to Omarchy's live `qs.Commons.Color` background, accent, and foreground roles so it follows the active desktop theme. If a role is unavailable, use the dark-purple Omarchy fallback `#0B0912`, `#8B5CF6`, and `#C4B5FD`.
- Each patron has one respectful English biography sentence derived from official patron and company profiles. Show it on the round intro and round-clear screens, and in a compact in-play information panel once claimed territory first reveals the portrait.

## Gals Panic pressure-system amendment

The second live playtest supersedes the earlier two-primary redirect model. The game now follows the later Gals Panic family more closely: one persistent boss moves freely through unclaimed territory, capturable minor enemies complicate cuts, boundary enemies pressure safe movement, and the boss rotates through readable projectile attacks. The purpose is arcade tension through interacting threats, not a bullet-hell conversion.

The pressure model is grounded in the original Qix lineage and later Gals Panic variants:

- Qix supplies the unclaimed-area threat, boundary Sparx, active-trail collision, and Fuse that punishes stopping during a cut.
- Later Gals Panic games supply a persistent stage boss, capturable or removable minor enemies, distinct per-stage projectile patterns, and escalating attack pressure.
- Volfied supplies the boss-containing-component rule: after a closure, the connected unclaimed component containing the boss remains active while other enclosed components become claimed.

Reference material:

- Qix Game Manual: https://www.thegameisafootarcade.com/wp-content/uploads/2017/04/Qix-Game-Manual.pdf
- Gals Panic arcade overview: https://www.arcade-museum.com/Videogame/gals-panic
- Gals Panic 3 overview and attack examples: https://www.mobygames.com/game/68419/gals-panic-3/
- Volfied manual: https://oldgamesdownload.com/wp-content/uploads/Volfied-Manual-DOS.pdf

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

- Every boss and minor enemy remains inside connected unclaimed territory. None may cross a claimed cell, active trail, or board edge.
- Each round has one persistent boss. It moves continuously at non-axis-aligned headings, reflects from claimed geometry, and periodically chooses a deterministic new diagonal or curved heading so it roams throughout its available component instead of repeating a short horizontal or vertical path.
- Minor roamers also move through unclaimed territory with independent diagonal headings. A minor caught inside newly claimed territory is removed immediately; the boss is never removed by an ordinary enclosure.
- Boundary Sparx move along claimed edges and can collide with the player. During the late-round time-pressure phase they become Super Sparx, reverse or reroute more aggressively, and remain confined to boundary paths.
- Stopping for 0.8 seconds while an active trail exists ignites one Fuse at the trail origin. The Fuse advances along the exact trail history toward the player and disappears on closure, full retraction, or life loss. Continued player movement prevents ignition; at most one Fuse exists.
- The boss owns one deterministic attack scheduler and uses the round's assigned Gals Panic-style pattern. Every attack has a 0.55–0.8 second visual and audio telegraph. Projectiles do not modify board cells and may cross claimed and unclaimed territory, as their purpose is to threaten both boundary safety and active cuts.
- Supported patterns are a single aimed orb, a shallow fan, a four-way cross, an X burst, and a slow limited-steering orb. Only one scheduled pattern fires at a time; later rounds alternate approved patterns rather than stacking simultaneous volleys.
- Projectiles, the boss, minor roamers, Fuse, and Sparx each cost exactly one life when touching the player. The boss, a minor roamer, Fuse, or a projectile touching any active-trail segment also costs exactly one life.
- A hit consumes the complete hazard event, enters the existing life-lost state, and cannot deduct another life during the restart transition.
- The player starts each campaign and each game-over retry with three lives.
- Losing a life restarts the current round from its initial board and timer.
- Losing the third life opens Game Over. `Retry Round` restores three lives and restarts the current round; it does not return to round one.

### 6.5 Projectile fairness

- No projectile may spawn overlapping the player, active trail, or a claimed boundary cell occupied by the player.
- A telegraph locks the pattern and aim snapshot before the projectile is emitted; the game does not silently retarget a normal aimed shot after the warning begins.
- The limited-steering orb has a visible distinct shape, a strict turn-rate cap, and a fixed lifetime. It cannot orbit indefinitely.
- The projectile cap is two active shots in rounds 1–2, three in rounds 3–5, four in rounds 6–8, and five in rounds 9–10. A scheduler skips a shot rather than exceeding the cap.
- At normal player speed, every emitted pattern leaves at least one reachable escape direction from the player's sampled position. Pattern spacing and telegraph time, not invisible invulnerability, provide fairness.
- Projectiles and telegraphs are visually distinct from the portrait, claim mask, enemies, and active trail without relying on color alone.

## 7. Difficulty and Round Order

Player speed is identical in every round. Retraction is always exactly 1.5 times player speed. Difficulty changes through time limits, boss patterns, minor-enemy pressure, boundary pressure, and the within-round tension phases below.

| Round | Patron | Time | Interior threats | Sparx | Boss pattern |
|---:|---|---:|---|---:|---|
| 1 | Jason Fried | 82s | Boss + 2 minor roamers | 1 | Slow aimed orb |
| 2 | Patrick Collison | 80s | Boss + 2 minor roamers | 1 | Shallow two-shot fan |
| 3 | Drew Houston | 78s | Boss + 2 minor roamers | 1 | Four-way cross |
| 4 | Jack Dorsey | 76s | Boss + 3 minor roamers | 1 | Slow limited-steering orb |
| 5 | Brendan Iribe | 74s | Boss + 3 minor roamers | 1 | Alternating shallow fans |
| 6 | Matthew Prince | 72s | Boss + 3 minor roamers | 2 | X burst |
| 7 | Michael Dell | 70s | Boss + 3 minor roamers | 2 | Aimed orb / fan rotation |
| 8 | Tobi Lütke | 68s | Boss + 3 minor roamers | 2 | Cross / aimed rotation |
| 9 | Peter Steinberger | 66s | Boss + 3 minor roamers | 2 | X / steering rotation |
| 10 | DHH | 65s | Boss + 3 minor roamers | 2 | Curated rotation of all patterns |

Round 1 is a real arcade round rather than a passive tutorial: diagonal threats and a slow telegraphed shot are active from the start. Its generous telegraph, cooldown, and projectile cap teach the rule without removing danger. Later rounds add at most one extra minor and one extra Sparx; most difficulty comes from pattern rotation and time pressure, so rounds 8–10 remain demanding but finishable.

Each round has three pressure phases:

1. **Opening:** the first two seconds are attack-safe so the board is readable; enemies move normally and the boss scheduler then begins.
2. **Pressure:** after half the timer has elapsed, boss attack cooldown shortens by 15% and enemy redirection becomes 10% more frequent without changing the global movement-speed cap.
3. **Panic:** at 20 seconds remaining, the HUD warns, Sparx use their Super Sparx behavior, and boss cooldown is 25% shorter than its opening value. During the final 10 seconds one warning tick plays per second.

Boss, minor-enemy, and Sparx movement speeds still use the smooth elapsed-time ramp and never exceed 35% above their round base speed. Attack cooldowns never fall below 1.8 seconds. Speed and attack state reset when a round restarts. All initial placements and pattern schedules are deterministic for a round, and no hazard may create an unavoidable collision during the first two seconds.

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

The top HUD is compact and separated from the board by a one-pixel amber rule. The player is bright white. Active trails, the boss, minor enemies, Sparx, projectiles, and claimed edges use distinct amber intensities and shapes, not color alone.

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
- A boss, minor enemy, Fuse, or projectile touching the player or active trail costs one life exactly once.
- Flood fill retains the boss-containing unclaimed component and removes minor enemies enclosed inside newly claimed components; the deterministic largest-component fallback is covered separately.
- Boss and minor-enemy movement supports diagonal headings, remains inside unclaimed territory under large fixed-step catch-up, and cannot tunnel through claimed cells or trails.
- Every boss pattern obeys its telegraph, cooldown, aim-lock, projectile-cap, and fixed-lifetime contract.
- Fuse ignition, trail traversal, cancellation, and one-hit behavior are deterministic.
- Holding Space across a closure preserves draw intent, allows claimed-boundary travel, and starts the next trail on entry into an unclaimed cell without a new Space press or key-repeat event.
- A blocked post-closure direction does not clear draw intent; changing only the arrow direction continues play.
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
