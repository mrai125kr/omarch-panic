# Omarch Panic Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build, verify, and package a ten-round Amber Phosphor territory-capture game as an offline Omarchy Quattro `bar-widget` plus windowed `overlay` plugin.

**Architecture:** A compact bar widget summons one resizable 16:10 QML `FloatingWindow` (1200×750 by default, 800×500 minimum). A pure JavaScript board engine owns the 120×68 logical grid, movement, trail history, retraction, enemies, collision, and flood fill; QML owns lifecycle, input, state transitions, cached Canvas rendering, and audio. All portraits, UI art, and sound files are bundled so runtime behavior is deterministic and offline.

**Tech Stack:** Omarchy 4.0 / Quattro, Quickshell, Qt 6.11 QML, JavaScript QML library modules, QtTest `qmltestrunner`, QtMultimedia `SoundEffect`, Image Gen, Git.

**Spec:** `docs/superpowers/specs/2026-08-26-omarch-panic-design.md`

## Global Constraints

- Plugin ID is exactly `io.github.mrai.omarch-panic`.
- Manifest schema is version 1 and declares `bar-widget` plus `overlay`.
- Runtime uses QML and bundled JavaScript only: no process execution, network calls, elevation, telemetry, install hooks, symlinks, or user-file writes.
- Board dimensions are exactly 120×68 logical cells and the rendered playfield is 16:10.
- Round clear threshold is 95%; campaign length is exactly ten rounds; lives are three.
- Player speed is fixed across rounds and retraction speed is exactly 1.5 times player speed.
- No round contains more than two primary enemies or two boundary sparks.
- The timer continues during drawing and retraction; warning presentation begins at 20 seconds and the final 10 seconds emit one warning tick per second without exceeding the 35% speed cap.
- Re-pressing Space during retraction stops at the current position and resumes drawing from that point.
- Keeping Space physically held through a successful closure immediately re-arms drawing from the new claimed boundary when the round continues.
- Player speed is 30 logical cells/second; static claim geometry is cached between closures to avoid full-grid Canvas work on every frame.
- The first round uses 82 seconds, two primary enemies, one spark, 0.16 redirect rate, 0.08 trail bias, and 0.22 speed ramp. All rounds remain capped at two primary enemies, two sparks, and 0.35 ramp.
- Closure keeps the largest remaining unclaimed component, claims every smaller enclosed component, and removes primary enemies captured inside newly claimed components.
- UI copy is English-only.
- Every round-data row includes a respectful one-sentence English patron biography; render it on intro, after first portrait reveal during play, and on round clear.
- Palette follows live `qs.Commons.Color.background/accent/foreground`; fallbacks are `#0B0912`, `#8B5CF6`, and `#C4B5FD`.
- Portraits are respectful, recognizable, non-sexual, newly generated likenesses; no Gals Panic assets or adult content.
- Runtime is offline and every portrait and sound asset is stored under `assets/`.
- The focused monitor alone receives the overlay; focus loss pauses play and clears held inputs.
- Publication and marketplace submission are excluded until the user separately authorizes the external action.

---

## Planned File Structure

```text
manifest.json                         Omarchy plugin identity and entry points
BarWidget.qml                         OP bar launcher only
OmarchPanic.qml                       Overlay lifecycle, focused screen, root composition
src/Theme.qml                         Live Omarchy palette and purple fallbacks
src/RoundData.js                      Immutable ten-round metadata and difficulty
src/BoardEngine.js                    Pure board, trail, fill, enemies, collision
src/GameController.qml                Campaign and per-round state machine
src/GameCanvas.qml                    Canvas board renderer and HUD
src/GameScreens.qml                   Title, intro, pause, results, game over, ending
src/AudioBus.qml                      Bundled SoundEffect routing and graceful disable
assets/concepts/amber-primary.png     Accepted production concept reference
assets/portraits/*.png                Ten 16:10 portrait assets
assets/audio/*.wav                    Original synthesized music and cues
tests/tst_RoundData.qml               Patron and difficulty contract tests
tests/tst_BoardEngine.qml             Movement, retraction, fill, enemy tests
tests/tst_GameController.qml          State-machine and campaign tests
tools/generate_audio.py               Deterministic original WAV asset generator
README.md                             Install, launch, controls, update, remove
LICENSE                               MIT code and original project asset license
preview.webp                          Marketplace preview
```

`Theme.qml` is the only color and typography token owner. `BoardEngine.js` imports no QML module and never references a visual object. `GameController.qml` exposes state to the two view components but does not paint. `GameCanvas.qml` emits gameplay intent signals and never advances campaign state directly.

### Task 1: Produce and Approve the Production Visual Concept and Portrait Set

**Files:**
- Create: `assets/concepts/amber-primary.png`
- Create: `assets/portraits/jason-fried.png`
- Create: `assets/portraits/patrick-collison.png`
- Create: `assets/portraits/drew-houston.png`
- Create: `assets/portraits/jack-dorsey.png`
- Create: `assets/portraits/brendan-iribe.png`
- Create: `assets/portraits/matthew-prince.png`
- Create: `assets/portraits/michael-dell.png`
- Create: `assets/portraits/tobi-lutke.png`
- Create: `assets/portraits/peter-steinberger.png`
- Create: `assets/portraits/dhh.png`

**Interfaces:**
- Consumes: approved Amber Phosphor flow in the design spec and official Omacom patron reference photos.
- Produces: one 1600×1000 concept image and ten 1600×1000 portrait images with faces kept inside the central 70% safe crop.

- [ ] **Step 1: Load and follow the installed `imagegen` skill**

Read the complete `imagegen/SKILL.md`. Use Image Gen for both the production concept and the portrait asset pass; do not substitute CSS sketches or raw official photographs.

- [ ] **Step 2: Generate the complete primary-screen concept**

Use this exact brief, preserving the approved screen inventory and copy:

```text
Create a polished 1600x1000 production concept for "OMARCH PANIC", a fullscreen
Omarchy Quattro arcade territory-capture game. Art direction: Amber Phosphor,
near-black brown #0C0905, phosphor amber #F5C66A, chalk white #FFF9E6, industrial
diagonal texture on unclaimed territory, grayscale sepia patron portrait under
claimed territory, restrained CRT scanlines, no gradients beyond local glow.
Show active gameplay, not a marketing page: compact top HUD reading exactly
"R04 · JACK DORSEY    CLAIM 63%    TIME 01:07    LIFE ◆◆◆", a bright white
player, amber orthogonal live trail, one round primary enemy, one boundary spark,
and a small label reading exactly "SPACE RELEASED · RETRACTING ×1.5". Keep all
UI text code-native in the implementation; the image is the visual specification.
No adult content, no anime pinup treatment, no Gals Panic branding or copied art.
Practical QML Canvas geometry, centered 16:10 board, clean letterbox, high legibility.
```

Save the accepted output as `assets/concepts/amber-primary.png` and show it to the user. Stop until the user approves the generated production concept.

- [ ] **Step 3: Generate ten consistent patron portraits**

For each official Omacom reference image, run one Image Gen edit with the person's exact name and this shared treatment:

```text
Create a respectful, recognizable waist-up editorial portrait of [FULL NAME],
matching the supplied reference identity. 1600x1000 landscape. Subject centered
inside the middle 70% safe crop, direct or slight three-quarter gaze, dark neutral
background, grayscale with a subtle warm sepia phosphor tint, crisp facial detail,
high contrast, restrained analog scanline grain. No text, logos, interface,
sexualization, parody, caricature, extra people, decorative frame, or bright color.
All ten portraits must read as one coherent Amber Phosphor series.
```

Use these exact identity/file mappings: Jason Fried → `jason-fried.png`; Patrick Collison → `patrick-collison.png`; Drew Houston → `drew-houston.png`; Jack Dorsey → `jack-dorsey.png`; Brendan Iribe → `brendan-iribe.png`; Matthew Prince → `matthew-prince.png`; Michael Dell → `michael-dell.png`; Tobi Lütke → `tobi-lutke.png`; Peter Steinberger → `peter-steinberger.png`; DHH → `dhh.png`.

- [ ] **Step 4: Verify dimensions, safe crop, and identity**

Run:

```bash
file assets/concepts/amber-primary.png assets/portraits/*.png
identify -format '%f %wx%h\n' assets/concepts/amber-primary.png assets/portraits/*.png
```

Expected: eleven PNG files, each exactly 1600×1000. Use `view_image` on the concept and a 5×2 contact sheet of the ten portraits. Confirm every subject is recognizable, no face is clipped, styling is consistent, and no image contains text or an extra person.

- [ ] **Step 5: Commit the accepted visual assets**

```bash
git add assets/concepts/amber-primary.png assets/portraits
git commit -m "art: add Amber Phosphor game assets"
```

### Task 2: Establish the Plugin Contract and Round Data

**Files:**
- Create: `manifest.json`
- Create: `BarWidget.qml`
- Create: `OmarchPanic.qml`
- Create: `src/Theme.qml`
- Create: `src/qmldir`
- Create: `src/RoundData.js`
- Create: `tests/tst_RoundData.qml`

**Interfaces:**
- Consumes: plugin ID, colors, roster, and timing table from the spec.
- Produces: `RoundData.count()`, `RoundData.at(index)`, `RoundData.isValid(round)`, `Theme` singleton tokens, bar widget summon action, overlay `open(payloadJson)` and `close()`.

- [ ] **Step 1: Write the failing round-data test**

Create `tests/tst_RoundData.qml`:

```qml
import QtQuick
import QtTest
import "../src/RoundData.js" as RoundData

TestCase {
  name: "RoundData"

  function test_contract() {
    compare(RoundData.count(), 10)
    compare(RoundData.at(0).name, "Jason Fried")
    compare(RoundData.at(0).seconds, 90)
    compare(RoundData.at(9).name, "DHH")
    compare(RoundData.at(9).seconds, 65)
  }

  function test_identity_and_difficulty() {
    const expectedHandles = ["@jasonfried", "@patrickc", "@drewhouston", "@jack",
      "@brendaniribe", "@eastdakota", "@MichaelDell", "@tobi", "@steipete", "@dhh"]
    for (let index = 0; index < RoundData.count(); index++) {
      const round = RoundData.at(index)
      compare(round.handle, expectedHandles[index])
      verify(RoundData.isValid(round))
      verify(round.speedRamp >= 0 && round.speedRamp <= 0.35)
      if (index > 0) verify(round.seconds < RoundData.at(index - 1).seconds)
    }
  }

  function test_out_of_range() {
    compare(RoundData.at(-1), null)
    compare(RoundData.at(10), null)
  }
}
```

- [ ] **Step 2: Run the test and confirm the missing-module failure**

Run:

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests/tst_RoundData.qml -o -,txt
```

Expected: FAIL because `src/RoundData.js` does not exist.

- [ ] **Step 3: Create the exact round-data API**

Create `src/RoundData.js` with `.pragma library`, a private ten-entry array, and these functions:

```javascript
.pragma library

var rounds = [
  { name: "Jason Fried", handle: "@jasonfried", organization: "37signals", seconds: 82, primaryEnemies: 2, sparks: 1, redirectRate: 0.16, trailBias: 0.08, speedRamp: 0.22, portrait: "jason-fried.png" },
  { name: "Patrick Collison", handle: "@patrickc", organization: "Stripe", seconds: 80, primaryEnemies: 2, sparks: 1, redirectRate: 0.18, trailBias: 0.08, speedRamp: 0.23, portrait: "patrick-collison.png" },
  { name: "Drew Houston", handle: "@drewhouston", organization: "Dropbox", seconds: 78, primaryEnemies: 2, sparks: 1, redirectRate: 0.20, trailBias: 0.10, speedRamp: 0.24, portrait: "drew-houston.png" },
  { name: "Jack Dorsey", handle: "@jack", organization: "Block", seconds: 76, primaryEnemies: 2, sparks: 1, redirectRate: 0.21, trailBias: 0.12, speedRamp: 0.26, portrait: "jack-dorsey.png" },
  { name: "Brendan Iribe", handle: "@brendaniribe", organization: "Sesame", seconds: 74, primaryEnemies: 2, sparks: 1, redirectRate: 0.22, trailBias: 0.14, speedRamp: 0.28, portrait: "brendan-iribe.png" },
  { name: "Matthew Prince", handle: "@eastdakota", organization: "Cloudflare", seconds: 72, primaryEnemies: 2, sparks: 2, redirectRate: 0.23, trailBias: 0.16, speedRamp: 0.30, portrait: "matthew-prince.png" },
  { name: "Michael Dell", handle: "@MichaelDell", organization: "Dell Technologies", seconds: 70, primaryEnemies: 2, sparks: 2, redirectRate: 0.24, trailBias: 0.18, speedRamp: 0.31, portrait: "michael-dell.png" },
  { name: "Tobi Lütke", handle: "@tobi", organization: "Shopify", seconds: 68, primaryEnemies: 2, sparks: 2, redirectRate: 0.26, trailBias: 0.21, speedRamp: 0.32, portrait: "tobi-lutke.png" },
  { name: "Peter Steinberger", handle: "@steipete", organization: "OpenClaw", seconds: 66, primaryEnemies: 2, sparks: 2, redirectRate: 0.28, trailBias: 0.25, speedRamp: 0.34, portrait: "peter-steinberger.png" },
  { name: "DHH", handle: "@dhh", organization: "Omarchy / 37signals", seconds: 65, primaryEnemies: 2, sparks: 2, redirectRate: 0.30, trailBias: 0.30, speedRamp: 0.35, portrait: "dhh.png" }
]

function clone(value) { return JSON.parse(JSON.stringify(value)) }
function count() { return rounds.length }
function at(index) { return index >= 0 && index < rounds.length ? clone(rounds[index]) : null }
function isValid(round) {
  return !!round && typeof round.name === "string" && /^@/.test(round.handle)
    && round.seconds > 0 && round.primaryEnemies > 0 && round.speedRamp <= 0.35
}
```

- [ ] **Step 4: Add manifest, theme singleton, bar launcher, and safe overlay skeleton**

Use this manifest contract:

```json
{
  "schemaVersion": 1,
  "id": "io.github.mrai.omarch-panic",
  "name": "Omarch Panic",
  "version": "1.0.0",
  "author": "mrai125kr",
  "description": "A ten-round territory-capture game celebrating Omarchy's $10M milestone.",
  "kinds": ["bar-widget", "overlay"],
  "entryPoints": { "barWidget": "BarWidget.qml", "overlay": "OmarchPanic.qml" },
  "barWidget": {
    "displayName": "Omarch Panic",
    "description": "Launch the $10M celebration game",
    "category": "Other",
    "allowMultiple": false,
    "defaultSection": "right"
  }
}
```

`BarWidget.qml` must call `root.bar.shell.summon(root.moduleName, "{}")` directly on left click; it must not call `bar.run()` or start a process. `OmarchPanic.qml` must define `opened`, `open(payloadJson)`, `close()`, and `dismiss()` with the same lifecycle pattern as the stock Omarchy overlays. `Theme.qml` declares the three locked colors and a monospace font fallback; `src/qmldir` registers it as a singleton.

- [ ] **Step 5: Run focused validation**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests/tst_RoundData.qml -o -,txt
omarchy plugin validate .
/usr/lib/qt6/bin/qmllint -I /usr/share/omarchy/shell BarWidget.qml OmarchPanic.qml src/Theme.qml
```

Expected: round tests PASS, plugin validation succeeds, and lint reports no errors.

- [ ] **Step 6: Commit the plugin contract**

```bash
git add manifest.json BarWidget.qml OmarchPanic.qml src/Theme.qml src/qmldir src/RoundData.js tests/tst_RoundData.qml
git commit -m "feat: scaffold Omarch Panic plugin"
```

### Task 3: Build Board Geometry, Boundary Movement, and Trail Creation

**Files:**
- Create: `src/BoardEngine.js`
- Create: `tests/tst_BoardEngine.qml`

**Interfaces:**
- Consumes: fixed 120×68 dimensions from the global constraints.
- Produces: `createBoard(width, height, startX, startY)`, `cellAt(board, x, y)`, `pressSpace(board)`, `releaseSpace(board)`, `stepPlayer(board, dx, dy)`, `trailCells(board)`, and result objects `{ moved, closed, hit, reason }`.

- [ ] **Step 1: Write failing tests for board creation and legal movement**

Create the first `TestCase` functions in `tests/tst_BoardEngine.qml`:

```qml
import QtQuick
import QtTest
import "../src/BoardEngine.js" as BoardEngine

TestCase {
  name: "BoardEngine"

  function test_outer_border_is_claimed() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    compare(BoardEngine.cellAt(board, 0, 0), BoardEngine.CLAIMED)
    compare(BoardEngine.cellAt(board, 11, 7), BoardEngine.CLAIMED)
    compare(BoardEngine.cellAt(board, 5, 4), BoardEngine.UNCLAIMED)
  }

  function test_boundary_and_draw_movement() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    verify(!BoardEngine.stepPlayer(board, 1, 0).moved)
    verify(BoardEngine.stepPlayer(board, 0, -1).moved)
    BoardEngine.pressSpace(board)
    verify(BoardEngine.stepPlayer(board, 1, 0).moved)
    compare(BoardEngine.cellAt(board, 1, 2), BoardEngine.TRAIL)
    compare(board.mode, "drawing")
  }

  function test_no_self_cross_or_direct_reverse() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.stepPlayer(board, 1, 0)
    BoardEngine.stepPlayer(board, 1, 0)
    verify(!BoardEngine.stepPlayer(board, -1, 0).moved)
    verify(!BoardEngine.stepPlayer(board, 0, 1).closed)
  }
}
```

- [ ] **Step 2: Run the board test and confirm failure**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -o -,txt
```

Expected: FAIL because the BoardEngine API is missing.

- [ ] **Step 3: Implement immutable constants and mutable board state**

Start `src/BoardEngine.js` with exact exported constants and state shape:

```javascript
.pragma library

var UNCLAIMED = 0
var CLAIMED = 1
var TRAIL = 2

function createBoard(width, height, startX, startY) {
  if (width < 4 || height < 4) throw new Error("board must be at least 4x4")
  var cells = new Array(width * height).fill(UNCLAIMED)
  var board = {
    width: width, height: height, cells: cells,
    player: { x: startX, y: startY },
    origin: { x: startX, y: startY },
    mode: "boundary", trail: [], retractProgress: 0,
    lastDirection: { x: 0, y: 0 }, claimedInterior: 0
  }
  for (var x = 0; x < width; x++) { setCell(board, x, 0, CLAIMED); setCell(board, x, height - 1, CLAIMED) }
  for (var y = 0; y < height; y++) { setCell(board, 0, y, CLAIMED); setCell(board, width - 1, y, CLAIMED) }
  if (cellAt(board, startX, startY) !== CLAIMED) throw new Error("start must be on claimed border")
  return board
}

function indexOf(board, x, y) { return y * board.width + x }
function inBounds(board, x, y) { return x >= 0 && y >= 0 && x < board.width && y < board.height }
function cellAt(board, x, y) { return inBounds(board, x, y) ? board.cells[indexOf(board, x, y)] : CLAIMED }
function setCell(board, x, y, value) { board.cells[indexOf(board, x, y)] = value }
function trailCells(board) { return board.trail.map(function(point) { return { x: point.x, y: point.y } }) }
```

Add `pressSpace`, `releaseSpace`, and `stepPlayer` so boundary moves accept only claimed neighbors, drawing moves accept only unclaimed neighbors, direct reversal is rejected, and reaching claimed territory returns `{ moved: true, closed: true, hit: false, reason: "closed" }` without inserting the closing claimed cell into the trail.

- [ ] **Step 4: Run the focused test**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -o -,txt
```

Expected: all three board tests PASS.

- [ ] **Step 5: Commit base movement**

```bash
git add src/BoardEngine.js tests/tst_BoardEngine.qml
git commit -m "feat: add board movement and trail engine"
```

### Task 4: Add 1.5× Retraction with Mid-Path Resume

**Files:**
- Modify: `src/BoardEngine.js`
- Modify: `tests/tst_BoardEngine.qml`

**Interfaces:**
- Consumes: Task 3 board state and trail history.
- Produces: `advanceRetraction(board, normalDistance)` where `normalDistance` is player-distance for the same tick and the function consumes exactly `normalDistance * 1.5` trail cells, retaining fractional distance in `board.retractProgress`.

- [ ] **Step 1: Add failing retraction tests**

Append these tests:

```qml
function drawingBoard() {
  const board = BoardEngine.createBoard(12, 8, 0, 3)
  BoardEngine.pressSpace(board)
  BoardEngine.stepPlayer(board, 1, 0)
  BoardEngine.stepPlayer(board, 1, 0)
  BoardEngine.stepPlayer(board, 1, 0)
  BoardEngine.stepPlayer(board, 1, 0)
  return board
}

function test_release_retracts_at_one_point_five() {
  const board = drawingBoard()
  BoardEngine.releaseSpace(board)
  compare(board.mode, "retracting")
  BoardEngine.advanceRetraction(board, 1)
  compare(board.trail.length, 3)
  compare(board.retractProgress, 0.5)
  BoardEngine.advanceRetraction(board, 1)
  compare(board.trail.length, 1)
  compare(board.retractProgress, 0)
}

function test_press_during_retraction_resumes_from_current_cell() {
  const board = drawingBoard()
  BoardEngine.releaseSpace(board)
  BoardEngine.advanceRetraction(board, 1)
  BoardEngine.pressSpace(board)
  compare(board.mode, "drawing")
  compare(board.player.x, 3)
  verify(BoardEngine.stepPlayer(board, 0, -1).moved)
  compare(board.trail.length, 4)
}

function test_full_retraction_restores_origin() {
  const board = drawingBoard()
  BoardEngine.releaseSpace(board)
  BoardEngine.advanceRetraction(board, 8)
  compare(board.mode, "boundary")
  compare(board.player.x, board.origin.x)
  compare(board.player.y, board.origin.y)
  compare(board.trail.length, 0)
}
```

- [ ] **Step 2: Confirm the retraction tests fail**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -o -,txt
```

Expected: FAIL because `advanceRetraction` is undefined.

- [ ] **Step 3: Implement fractional retraction and resume**

Use this state transition:

```javascript
function releaseSpace(board) {
  if (board.mode === "drawing" && board.trail.length > 0) board.mode = "retracting"
  return board.mode
}

function pressSpace(board) {
  if (board.mode === "retracting") {
    board.mode = "drawing"
    board.retractProgress = 0
  } else if (board.mode === "boundary") {
    board.mode = "drawing"
    board.origin = { x: board.player.x, y: board.player.y }
    board.lastDirection = { x: 0, y: 0 }
  }
  return board.mode
}

function advanceRetraction(board, normalDistance) {
  if (board.mode !== "retracting") return { moved: false, returned: false }
  board.retractProgress += normalDistance * 1.5
  var removed = 0
  while (board.retractProgress >= 1 && board.trail.length > 0) {
    var point = board.trail.pop()
    setCell(board, point.x, point.y, UNCLAIMED)
    board.retractProgress -= 1
    removed++
    var tail = board.trail.length ? board.trail[board.trail.length - 1] : board.origin
    board.player = { x: tail.x, y: tail.y }
  }
  if (board.trail.length === 0) {
    board.player = { x: board.origin.x, y: board.origin.y }
    board.mode = "boundary"
    board.retractProgress = 0
    board.lastDirection = { x: 0, y: 0 }
    return { moved: removed > 0, returned: true }
  }
  return { moved: removed > 0, returned: false }
}
```

- [ ] **Step 4: Run all board tests**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -o -,txt
```

Expected: PASS, including exact `0.5` fractional carry and mid-path resume.

- [ ] **Step 5: Commit retraction behavior**

```bash
git add src/BoardEngine.js tests/tst_BoardEngine.qml
git commit -m "feat: add resumable trail retraction"
```

### Task 5: Add Flood Fill, Claimed Percentage, Enemies, Sparks, and Collision

**Files:**
- Modify: `src/BoardEngine.js`
- Modify: `tests/tst_BoardEngine.qml`

**Interfaces:**
- Consumes: closed trail state from Tasks 3–4.
- Produces: `resolveClosure(board, primaryEnemies)`, `claimedRatio(board)`, `createPrimaryEnemy(x,y,vx,vy,speed)`, `createSpark(pathIndex,direction,speed)`, `rebuildBoundaryPath(board)`, `advanceEnemies(board,enemies,sparks,dt,speedMultiplier,trailBias)`, and `{ hit, reason }` collision results.

- [ ] **Step 1: Add failing fill and collision tests**

Append exact fixtures and assertions:

```qml
function test_fill_claims_only_enemy_free_component() {
  const board = BoardEngine.createBoard(10, 8, 0, 3)
  BoardEngine.pressSpace(board)
  for (let x = 0; x < 5; x++) BoardEngine.stepPlayer(board, 1, 0)
  while (board.player.y > 0) BoardEngine.stepPlayer(board, 0, -1)
  const result = BoardEngine.resolveClosure(board, [{ x: 7, y: 4 }])
  verify(result.claimed > 0)
  compare(BoardEngine.cellAt(board, 2, 4), BoardEngine.CLAIMED)
  compare(BoardEngine.cellAt(board, 7, 4), BoardEngine.UNCLAIMED)
}

function test_percentage_excludes_outer_border() {
  const board = BoardEngine.createBoard(6, 6, 0, 2)
  compare(BoardEngine.claimedRatio(board), 0)
  BoardEngine.setCellForTest(board, 1, 1, BoardEngine.CLAIMED)
  fuzzyCompare(BoardEngine.claimedRatio(board), 1 / 16, 0.0001)
}

function test_enemy_touching_trail_hits_once() {
  const board = drawingBoard()
  const enemy = BoardEngine.createPrimaryEnemy(4, 3, -1, 0, 1)
  const result = BoardEngine.advanceEnemies(board, [enemy], [], 1, 1, 0)
  verify(result.hit)
  compare(result.reason, "primary-trail")
}

function test_speed_multiplier_caps_at_one_point_three_five() {
  compare(BoardEngine.speedMultiplier(1, 1, 0.35), 1.35)
  compare(BoardEngine.speedMultiplier(0.5, 1, 0.35), 1.175)
}
```

- [ ] **Step 2: Run and observe the missing fill/enemy API failures**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -o -,txt
```

Expected: FAIL on the first undefined Task 5 function.

- [ ] **Step 3: Implement closure resolution and percentage**

`resolveClosure` must temporarily treat every trail cell as claimed, breadth-first search every remaining unclaimed component, retain the largest component (stable discovery order breaks equal-size ties), claim every smaller enclosed component, remove from the supplied primary-enemy array every enemy whose current rounded cell lies in a newly claimed component, clear trail history, set `mode` to `boundary`, and return `{ claimed, ratio, removedEnemies }`. `claimedRatio` divides claimed interior cells by `(width - 2) * (height - 2)`. Export `setCellForTest` as a narrow test seam that delegates to the private setter.

Use queue arrays with an integer head index; do not call `Array.shift()` inside the grid flood fill.

- [ ] **Step 4: Implement deterministic enemies and claimed-boundary sparks**

Primary enemy positions use floating-point `x/y`, velocity vectors, and a seeded direction selector passed through board state. `advanceEnemies` subdivides movement so no substep exceeds 0.4 cell, bounces before entering claimed cells, applies `trailBias` toward the nearest active-trail cell only when a redirect occurs, and checks every substep for player/trail contact.

`rebuildBoundaryPath` returns claimed cells adjacent to at least one unclaimed cell, ordered into connected edge walks. A spark stores `{ path, index, direction, progress, speed }`; `advanceEnemies` advances progress and wraps its index on the selected path. Rebuild spark paths only after a successful closure.

```javascript
function speedMultiplier(elapsedFraction, base, ramp) {
  return base * (1 + Math.min(1, Math.max(0, elapsedFraction)) * Math.min(0.35, ramp))
}
```

- [ ] **Step 5: Run the complete engine test suite**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -o -,txt
```

Expected: every movement, retraction, fill, percentage, enemy, and cap test PASS.

- [ ] **Step 6: Commit gameplay simulation**

```bash
git add src/BoardEngine.js tests/tst_BoardEngine.qml
git commit -m "feat: add claims enemies and collision"
```

### Task 6: Build the Campaign and Round State Machine

**Files:**
- Create: `src/GameController.qml`
- Create: `tests/tst_GameController.qml`

**Interfaces:**
- Consumes: `RoundData.at(index)` and every public BoardEngine function.
- Produces: properties `state`, `roundIndex`, `round`, `board`, `lives`, `secondsRemaining`, `claimRatio`, `heldDirections`, `spaceHeld`; signals `frameChanged()`, `soundRequested(string)`, `closeRequested()`; methods `showTitle()`, `startCampaign()`, `startRound(index)`, `pressKey(key)`, `releaseKey(key)`, `advance(milliseconds)`, `pause()`, `resume()`, `retryRound()`, `nextRound()`.

- [ ] **Step 1: Write failing controller-state tests**

Create `tests/tst_GameController.qml` using a `Component` that instantiates `GameController`:

```qml
import QtQuick
import QtTest
import "../src"

TestCase {
  name: "GameController"
  when: windowShown

  Component { id: subject; GameController { autoTick: false } }

  function test_campaign_starts_with_three_lives() {
    const game = createTemporaryObject(subject, this)
    game.startCampaign()
    compare(game.roundIndex, 0)
    compare(game.lives, 3)
    compare(game.state, "round-intro")
  }

  function test_focus_pause_clears_input() {
    const game = createTemporaryObject(subject, this)
    game.startCampaign(); game.beginPlayForTest()
    game.pressKey(Qt.Key_Right); game.pressKey(Qt.Key_Space)
    game.pause()
    compare(game.state, "paused")
    compare(Object.keys(game.heldDirections).length, 0)
    verify(!game.spaceHeld)
  }

  function test_third_hit_enters_game_over_and_retry_keeps_round() {
    const game = createTemporaryObject(subject, this)
    game.startRound(4); game.beginPlayForTest()
    game.loseLifeForTest(); game.loseLifeForTest(); game.loseLifeForTest()
    compare(game.state, "game-over")
    game.retryRound()
    compare(game.roundIndex, 4)
    compare(game.lives, 3)
  }

  function test_round_ten_clear_enters_ending() {
    const game = createTemporaryObject(subject, this)
    game.startRound(9); game.beginPlayForTest(); game.clearRoundForTest()
    compare(game.state, "ending")
  }
}
```

- [ ] **Step 2: Run and confirm the controller type is missing**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests/tst_GameController.qml -import . -o -,txt
```

Expected: FAIL because `GameController` is unavailable.

- [ ] **Step 3: Implement the explicit state machine and fixed-step loop**

`GameController.qml` must use a 16ms `Timer`, accumulate elapsed milliseconds, and advance simulation in fixed 1/60-second steps with a maximum of five catch-up steps per tick. `autoTick` defaults true and is false in tests. Direction priority is most-recently-pressed; opposing held directions do not cancel the previous valid direction.

Space press/release delegates to `BoardEngine.pressSpace` and `BoardEngine.releaseSpace`. `advance()` updates retraction, player motion, enemies, timer, claim ratio, and transitions. A collision calls one guarded `loseLife()` and ignores subsequent collision results until the new round instance is created.

Round intro lasts 1.5 seconds; life-lost feedback lasts 0.6 seconds; round clear advances only on Space; timer reaching zero uses the same single-hit guard as collision. The timer runs during drawing and retraction. `advance()` changes the HUD warning property when 20 seconds remain and emits `soundRequested("warning")` exactly once for each integer second from 10 through 1.

- [ ] **Step 4: Run controller and engine tests together**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests -import . -o -,txt
```

Expected: all test cases PASS.

- [ ] **Step 5: Commit the controller**

```bash
git add src/GameController.qml tests/tst_GameController.qml
git commit -m "feat: add ten-round game state machine"
```

### Task 7: Implement the Amber Phosphor Overlay, Canvas, Screens, and Audio

**Files:**
- Modify: `OmarchPanic.qml`
- Modify: `BarWidget.qml`
- Create: `src/GameCanvas.qml`
- Create: `src/GameScreens.qml`
- Create: `src/AudioBus.qml`
- Create: `tools/generate_audio.py`
- Create: `assets/audio/title-loop.wav`
- Create: `assets/audio/play-loop.wav`
- Create: `assets/audio/move.wav`
- Create: `assets/audio/retract.wav`
- Create: `assets/audio/claim.wav`
- Create: `assets/audio/hit.wav`
- Create: `assets/audio/warning.wav`
- Create: `assets/audio/clear.wav`
- Create: `assets/audio/ending.wav`

**Interfaces:**
- Consumes: controller properties/signals, Theme tokens, portrait files, accepted concept.
- Produces: working keyboard-first title-to-game interaction, deterministic Canvas renderer, complete secondary screens, and `AudioBus.play(name)`.

- [ ] **Step 1: Generate original audio fixtures deterministically**

Create `tools/generate_audio.py` using only Python standard-library `wave`, `math`, `struct`, and `pathlib`. It writes mono 44.1kHz 16-bit WAV files. Use square-wave notes with a 4ms attack/release envelope and these exact cues:

```python
CUES = {
    "move.wav": [(880, 0.025)],
    "retract.wav": [(660, 0.035), (520, 0.035)],
    "claim.wav": [(440, 0.06), (660, 0.06), (880, 0.10)],
    "hit.wav": [(180, 0.10), (120, 0.16)],
    "warning.wav": [(920, 0.045)],
    "clear.wav": [(440, 0.08), (554, 0.08), (659, 0.08), (880, 0.20)],
    "ending.wav": [(220, 0.10), (330, 0.10), (440, 0.10), (660, 0.15), (880, 0.30)],
}
```

Create `title-loop.wav` as eight seconds of a sparse A-minor pulse and `play-loop.wav` as eight seconds of a lower, faster A-minor ostinato. The last 20ms must fade to zero to avoid loop clicks.

Run:

```bash
/home/mrai/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/bin/python3 tools/generate_audio.py
file assets/audio/*.wav
```

Expected: nine valid PCM mono 44100Hz WAV files.

- [ ] **Step 2: Implement Canvas rendering from engine state**

`GameCanvas.qml` uses one `Canvas` with `renderStrategy: Canvas.Cooperative`. On each `frameChanged`, request paint. The paint order is fixed:

1. clear with `Theme.background`;
2. create a path of claimed-cell rectangles, clip, and draw the active portrait;
3. draw the unclaimed diagonal texture;
4. draw claimed boundary lines;
5. draw active trail and retraction pulse;
6. draw primary enemies, sparks, and player with shape differences;
7. restore context and leave HUD text to QML `Text` items.

Cache the portrait with `Canvas.loadImage`. Repaint on `imageLoaded`. If loading fails, render the patron name centered beneath the same claim mask.

- [ ] **Step 3: Implement screen and keyboard composition**

`OmarchPanic.qml` follows the stock fullscreen `PanelWindow` overlay contract:

```qml
PanelWindow {
  visible: root.opened
  anchors { top: true; right: true; bottom: true; left: true }
  color: "transparent"
  WlrLayershell.namespace: "omarch-panic"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  exclusionMode: ExclusionMode.Ignore
}
```

Resolve the target screen from `Hyprland.focusedMonitor.name` to a matching `Quickshell.screens` entry before setting `opened = true`. Center a 16:10 game root inside the window and render near-black letterbox outside it.

The focused key catcher accepts arrow press/release, Space press/release, Enter, and Escape. Ignore `event.isAutoRepeat` for Space and Escape. On window visibility or focus loss, call `controller.pause()` and `controller.clearInput()`.

`GameScreens.qml` must render the exact title, intro, pause, round-clear, game-over, and ending copy in the spec. Menu selection uses Up/Down and Enter; Space advances title, intro, round clear, and ending where specified.

- [ ] **Step 4: Wire audio with graceful failure**

`AudioBus.qml` owns nine `SoundEffect` instances. `play(name)` restarts only one-shot cues and chooses the correct loop from controller state. If a source reports `SoundEffect.Error`, set its per-source enabled flag false and emit one warning; gameplay continues.

- [ ] **Step 5: Lint and run all logic tests**

```bash
/usr/lib/qt6/bin/qmllint -I /usr/share/omarchy/shell BarWidget.qml OmarchPanic.qml src/*.qml
/usr/lib/qt6/bin/qmltestrunner -input tests -import . -o -,txt
omarchy plugin validate .
```

Expected: no lint errors, all tests PASS, plugin validation succeeds.

- [ ] **Step 6: Compare the first viewport against the accepted concept**

Install the current working tree into the exact user plugin path using the Omarchy plugin workflow, enable it, open the overlay, and capture a 1600×1000 screenshot. Use `view_image` on both `assets/concepts/amber-primary.png` and the screenshot in the same QA pass. Record copy, layout, typography, palette, portrait treatment, spacing, player/trail/enemy geometry, and motion discrepancies in `docs/qa/fidelity-ledger.md`; fix every material mismatch before continuing.

- [ ] **Step 7: Commit the playable presentation**

```bash
git add OmarchPanic.qml BarWidget.qml src/GameCanvas.qml src/GameScreens.qml src/AudioBus.qml tools/generate_audio.py assets/audio docs/qa/fidelity-ledger.md
git commit -m "feat: add Amber Phosphor game presentation"
```

### Task 8: Integrate All Ten Rounds and Verify the Complete Campaign

**Files:**
- Modify: `src/GameController.qml`
- Modify: `src/GameCanvas.qml`
- Modify: `src/GameScreens.qml`
- Modify: `tests/tst_GameController.qml`
- Create: `tests/tst_Campaign.qml`

**Interfaces:**
- Consumes: complete controller, renderer, assets, and round data.
- Produces: round 1 through round 10 progression, deterministic debug completion hook, and final montage.

- [ ] **Step 1: Add a failing deterministic campaign test**

Create `tests/tst_Campaign.qml`:

```qml
import QtQuick
import QtTest
import "../src"

TestCase {
  name: "Campaign"
  Component { id: subject; GameController { autoTick: false } }

  function test_all_rounds_reach_ending_in_order() {
    const game = createTemporaryObject(subject, this)
    game.startCampaign()
    for (let index = 0; index < 10; index++) {
      compare(game.roundIndex, index)
      game.beginPlayForTest()
      game.clearRoundForTest()
      if (index < 9) game.nextRound()
    }
    compare(game.state, "ending")
  }

  function test_retry_never_changes_patron() {
    const game = createTemporaryObject(subject, this)
    game.startRound(7)
    const name = game.round.name
    game.beginPlayForTest(); game.loseLifeForTest(); game.retryRound()
    compare(game.roundIndex, 7)
    compare(game.round.name, name)
  }
}
```

- [ ] **Step 2: Run and confirm the first missing integration behavior**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests/tst_Campaign.qml -import . -o -,txt
```

Expected: FAIL until `nextRound()` and retry state transitions match the test.

- [ ] **Step 3: Finish campaign transitions and ending montage**

Make `nextRound()` increment exactly once from round-clear, create a fresh board and timer, and enter round-intro. On round index 9 clear, enter ending without creating round index 10. The ending montage loads all ten portrait sources in a 5×2 grid, labels each with surname or `DHH`, and keeps `$10M COMPLETE` as the single dominant heading. Beneath it render exactly `THANK YOU, FOUNDING PATRONS`, `Ten people backed a freer, more personal future for computing.`, `May their support help Linux grow bolder, more beautiful, and more open.`, `THE NEXT DESKTOP IS OURS TO BUILD.`, and `omarchy.org/news/2026/08/omacom-foundation-funding-hits-10m/`. The URL is plain code-native text and never calls `Qt.openUrlExternally` or a process.

Keep `beginPlayForTest`, `clearRoundForTest`, and `loseLifeForTest` behind `property bool testHooksEnabled: !autoTick`; each function throws when `testHooksEnabled` is false so production input cannot invoke it.

- [ ] **Step 4: Run the full automated suite**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests -import . -o -,txt
/usr/lib/qt6/bin/qmllint -I /usr/share/omarchy/shell BarWidget.qml OmarchPanic.qml src/*.qml
omarchy plugin validate .
```

Expected: all tests PASS, lint has no errors, and manifest validation succeeds.

- [ ] **Step 5: Perform keyboard campaign QA**

Use the live plugin overlay to verify:

1. title → round 1 via Space;
2. boundary movement without Space;
3. drawing with Space held;
4. release begins visibly faster 1.5× retraction;
5. re-press stops retraction and resumes from that point;
6. enemy/trail collision removes one life and restarts the same round;
7. 95% claim reaches round clear;
8. deterministic debug completion traverses all ten patrons in order;
9. DHH clear reaches `$10M COMPLETE`;
10. Escape and focus loss pause without a stuck key on resume.

- [ ] **Step 6: Commit campaign integration**

```bash
git add src/GameController.qml src/GameCanvas.qml src/GameScreens.qml tests/tst_GameController.qml tests/tst_Campaign.qml
git commit -m "feat: complete ten-round campaign"
```

### Task 9: Package, Document, and Run Final Omarchy QA

**Files:**
- Create: `README.md`
- Create: `LICENSE`
- Create: `preview.webp`
- Modify: `docs/qa/fidelity-ledger.md`

**Interfaces:**
- Consumes: fully verified local plugin.
- Produces: marketplace-ready repository with install/update/remove instructions and final evidence.

- [ ] **Step 1: Write README with exact user commands**

README sections and commands are fixed:

```text
Install:  omarchy plugin add https://github.com/mrai/omarch-panic.git --enable
Launch:   click OP in the Omarchy bar
IPC:      omarchy-shell shell summon io.github.mrai.omarch-panic '{}'
Update:   omarchy plugin update io.github.mrai.omarch-panic
Remove:   omarchy plugin remove io.github.mrai.omarch-panic
Controls: Arrows move; hold Space and move to claim; release Space to retract;
          press Space during retraction to stop and resume; Escape pauses.
```

State that the game is unofficial, has no affiliation or endorsement, contains original generated portrait art, runs offline, executes inside the unsandboxed Omarchy shell like all shell plugins, and performs no process, network, elevation, telemetry, or user-file operations.
Link the same official announcement in README using `https://omarchy.org/news/2026/08/omacom-foundation-funding-hits-10m/`.

- [ ] **Step 2: Add license and marketplace preview**

Use the MIT License for source code and original project assets, with copyright year 2026 and holder `mrai125kr`. Create `preview.webp` from the accepted 1600×1000 implementation screenshot at 1600×1000, WebP quality 90; do not use the concept image as the marketplace preview.

Run:

```bash
identify -format '%f %wx%h %[channels]\n' preview.webp assets/portraits/*.png
find . -type l -print
```

Expected: preview is 1600×1000, portraits are 1600×1000, and the symlink search prints nothing.

- [ ] **Step 3: Run final automated checks once**

```bash
/usr/lib/qt6/bin/qmltestrunner -input tests -import . -o -,txt
/usr/lib/qt6/bin/qmllint -I /usr/share/omarchy/shell BarWidget.qml OmarchPanic.qml src/*.qml
omarchy plugin validate .
git diff --check
```

Expected: tests PASS, no lint errors, plugin validation succeeds, and `git diff --check` has no output.

- [ ] **Step 4: Run final live-plugin checks at three viewport classes**

Verify the enabled plugin at 16:9, 16:10, and ultrawide monitor geometries. For each, check centered 16:10 board, unclipped HUD, letterbox agreement with the active Omarchy background role, readable minimum type, portrait mask alignment, pause on focus loss, and clean close/reopen. Remove the live test installation using `omarchy plugin remove io.github.mrai.omarch-panic --yes`, then verify the exact plugin directory is absent; never delete it directly.

- [ ] **Step 5: Complete the fidelity ledger**

Record at least these eight comparison points: exact visible copy, first-viewport composition, type scale, active-theme palette mapping, scanline/portrait treatment, board/letterbox spacing, player/trail/enemy shape hierarchy, and motion/retraction feedback. Mark each mismatch with concept evidence, render evidence, and the applied fix. State explicitly whether any intentional deviation remains.

- [ ] **Step 6: Review the final diff and commit the package**

```bash
git status --short
git diff --stat HEAD
git diff --check
git add README.md LICENSE preview.webp docs/qa/fidelity-ledger.md
git commit -m "docs: package Omarch Panic for Omarchy"
git status --short
```

Expected: final `git status --short` is empty. Do not create a remote repository, push commits, or submit to the marketplace without separate explicit authorization.
