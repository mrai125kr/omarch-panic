# Gals Panic Rules Revision Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the current low-pressure Qix hybrid with the approved Gals Panic S-style 80% campaign, persistent held-Space movement, stage bosses and minor enemies, projectiles and capture items, and a DHH player avatar.

**Architecture:** Keep `BoardEngine.js` responsible for grid ownership, player motion, retraction, and boss-aware component filling. Add `GalsPanicEngine.js` as a deterministic simulation module for the boss, minor enemies, attacks, projectiles, items, and temporary effects; `GameController.qml` advances both engines at the existing fixed 60 Hz step and exposes render state. `GameCanvas.qml` renders simulation state and overlays the existing DHH portrait as a two-cell visual marker over a one-cell logical collision point.

**Tech Stack:** Omarchy 4.0 / Quattro, Quickshell, Qt 6.11 QML, JavaScript QML library modules, QtTest `qmltestrunner`, QtMultimedia `SoundEffect`, Python 3 deterministic PCM generator, Git.

**Spec:** `docs/superpowers/specs/2026-08-26-omarch-panic-design.md`

## Global Constraints

- The game and all user-facing copy remain English-only.
- The default surface remains a resizable 1200×750 floating window with an 800×500 minimum.
- The plugin remains fully offline and adds no process execution, runtime download, telemetry, elevated action, or user-file mutation.
- Player base speed remains 30 logical cells per second; retraction remains exactly 1.5 times current player speed.
- A physical Space hold survives ordinary closures and permits claimed-boundary movement before automatically starting the next cut.
- Round clear occurs at 80%; 100% is optional Perfect Clear; the live HUD retains `CLAIM ##%` while the round-clear screen shows no claim percentage.
- Every round contains one persistent boss and two to four capturable minor enemies, all confined to unclaimed territory.
- Enemy, projectile, or hostile hazard contact with the player or active trail costs exactly one life per resolved hit.
- The in-game player marker uses the bundled DHH portrait; the bar launcher remains `OP`.
- Preserve all patron identities, biographies, portrait files, adaptive Omarchy theme binding, gratitude ending copy, and official funding URL.
- Do not copy Gals Panic art, audio, characters, branding, adult content, or stage layouts.

---

## File Structure

- Modify `src/BoardEngine.js`: persistent draw-intent-compatible movement and boss-containing component retention.
- Create `src/GalsPanicEngine.js`: deterministic boss/minor movement, attacks, projectiles, item spawning, effects, and collision.
- Modify `src/GameController.qml`: 80% rule, 180-second clock, stage simulation orchestration, item effects, and public render properties.
- Modify `src/RoundData.js`: ten Gals Panic-style stage profiles and validation.
- Modify `src/GameCanvas.qml`: boss/minor/projectile/item rendering and DHH avatar overlay.
- Modify `src/GameScreens.qml`: remove the round-clear claim result.
- Modify `src/AudioBus.qml`, `tools/generate_audio.py`, and `assets/audio/`: original attack and item cues.
- Modify `tests/tst_BoardEngine.qml`: draw-intent and boss-component regressions.
- Create `tests/tst_GalsPanicEngine.qml`: deterministic simulation coverage.
- Modify `tests/tst_GameController.qml`, `tests/tst_RoundData.qml`, `tests/tst_GameCanvas.qml`, and `tests/tst_Campaign.qml`: controller, data, presentation, and campaign contracts.
- Modify `tests/tst_PatronBios.qml`: update its GameCanvas controller stub to the new render-state interface.
- Modify `README.md` and `docs/qa/fidelity-ledger.md`: final rules and live QA evidence.
- Replace `preview.webp` only after the installed live build visibly demonstrates the new game state.

---

### Task 1: Canonical Round Contract and Result Copy

**Files:**
- Modify: `src/RoundData.js`
- Modify: `src/GameController.qml`
- Modify: `src/GameScreens.qml`
- Modify: `tests/tst_RoundData.qml`
- Modify: `tests/tst_GameController.qml`
- Modify: `tests/tst_Campaign.qml`

**Interfaces:**
- Consumes: existing patron metadata returned by `RoundData.at(index)`.
- Produces: round objects with `seconds`, `minorEnemies`, `bossProfile`, `bossSpeed`, `minorSpeed`, `attackIntervalMs`, and `itemIntervalMs`; `GameController.roundClearTarget === 0.80`.

- [ ] **Step 1: Write failing round-data and clear-threshold tests**

Replace the old difficulty assertions with this contract:

```qml
function test_gals_panic_stage_contract() {
  const expectedMinors = [2, 2, 2, 3, 3, 3, 3, 4, 4, 4]
  const expectedProfiles = ["aimed", "spread", "cross", "homing", "slow-field",
    "x-burst", "spawn-aimed", "cross-aimed", "x-homing", "rotation"]
  for (let index = 0; index < RoundData.count(); index++) {
    const round = RoundData.at(index)
    compare(round.seconds, 180)
    compare(round.minorEnemies, expectedMinors[index])
    compare(round.bossProfile, expectedProfiles[index])
    verify(round.bossSpeed > 0)
    verify(round.minorSpeed > 0)
    verify(round.attackIntervalMs >= 2200)
    compare(round.itemIntervalMs, 15000)
    verify(RoundData.isValid(round))
  }
}

function test_round_clear_threshold_is_eighty_percent() {
  const game = makeGame()
  compare(game.roundClearTarget, 0.80)
  verify(!game._isRoundClear(0.7999))
  verify(game._isRoundClear(0.80))
}
```

In `tests/tst_Campaign.qml`, add a recursive text check and assert the completed screen has no claim result:

```qml
function containsText(item, pattern) {
  if (item && typeof item.text === "string" && pattern.test(item.text)) return true
  const children = item && item.children ? item.children : []
  for (let index = 0; index < children.length; index++)
    if (containsText(children[index], pattern)) return true
  return false
}

function test_round_clear_omits_claim_result() {
  controller.startCampaign()
  controller.beginPlayForTest()
  controller.clearRoundForTest()
  verify(!containsText(screens, /^CLAIMED?\s+\d+%$/))
}
```

- [ ] **Step 2: Run the focused tests and confirm RED**

Run:

```bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_RoundData.qml -import . -o -,txt
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GameController.qml -import . -o -,txt
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_Campaign.qml -import . -o -,txt
```

Expected: failures report 82/65-second legacy values, `0.95`, missing Gals Panic fields, and the visible `CLAIMED ##%` round-clear text.

- [ ] **Step 3: Implement the stage data and copy contract**

Give all ten entries `seconds: 180` and the exact profile/count arrays from Step 1. Use these monotonic values:

```javascript
var bossSpeeds = [7.0, 7.3, 7.6, 7.9, 8.2, 8.5, 8.8, 9.1, 9.4, 9.7]
var minorSpeeds = [7.8, 8.0, 8.2, 8.4, 8.6, 8.8, 9.0, 9.2, 9.4, 9.6]
var attackIntervals = [4200, 4000, 3800, 3600, 3400, 3200, 3000, 2800, 2500, 2200]
```

Update validation to require the produced fields, change `roundClearTarget` to `0.80`, and remove the `CLAIMED ...%` `Text` item from the round-clear column. Do not remove the live HUD `CLAIM ##%` in `GameCanvas.qml`.

- [ ] **Step 4: Run focused tests and confirm GREEN**

Run the three commands from Step 2. Expected: all three files pass.

- [ ] **Step 5: Commit the canonical rule contract**

```bash
git add src/RoundData.js src/GameController.qml src/GameScreens.qml tests/tst_RoundData.qml tests/tst_GameController.qml tests/tst_Campaign.qml
git commit -m "feat: adopt Gals Panic stage contract"
```

---

### Task 2: Persistent Held-Space Movement

**Files:**
- Modify: `src/BoardEngine.js`
- Modify: `src/GameController.qml`
- Modify: `tests/tst_BoardEngine.qml`
- Modify: `tests/tst_GameController.qml`

**Interfaces:**
- Consumes: controller-owned `spaceHeld` physical-input latch and existing `board.motion` interpolation.
- Produces: `BoardEngine.advancePlayer(board, dx, dy, normalDistance, drawIntent)`; ordinary closure always returns `board.mode === "boundary"` without clearing controller input.

- [ ] **Step 1: Write failing input-state regressions**

Add engine tests that exercise both boundary travel and a new cut without another Space transition:

```qml
function test_draw_intent_moves_along_boundary_then_enters_unclaimed() {
  const board = BoardEngine.createBoard(8, 6, 0, 3)
  const boundaryMove = BoardEngine.advancePlayer(board, 0, -1, 1, true)
  verify(boundaryMove.moved)
  compare(board.mode, "boundary")
  const drawMove = BoardEngine.advancePlayer(board, 1, 0, 1, true)
  verify(drawMove.moved)
  compare(board.mode, "drawing")
  compare(BoardEngine.cellAt(board, 1, 2), BoardEngine.TRAIL)
}

function test_space_release_on_boundary_disables_new_cut() {
  const board = BoardEngine.createBoard(8, 6, 0, 3)
  verify(!BoardEngine.advancePlayer(board, 1, 0, 1, false).moved)
  compare(board.mode, "boundary")
}
```

Replace the current controller re-arm assertion with a complete closure followed by boundary travel and a second cut while `spaceHeld` never changes to false. Record a `SignalSpy` on `spaceHeldChanged` and assert it fires once for the initial press and not on closure.

- [ ] **Step 2: Run focused tests and confirm RED**

```bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -import . -o -,txt
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GameController.qml -import . -o -,txt
```

Expected: the engine rejects boundary movement with draw intent or forces `drawing`, and the controller stalls after closure.

- [ ] **Step 3: Separate physical intent from board mode**

Change the engine contract as follows:

```javascript
function advancePlayer(board, dx, dy, normalDistance, drawIntent) {
  // Retraction and in-flight motion retain their existing interpolation rules.
  // From boundary: CLAIMED boundary target => boundary motion.
  // From boundary: UNCLAIMED target + drawIntent => initialize origin and draw motion.
  // From boundary: UNCLAIMED target + !drawIntent => reject.
}
```

`pressSpace(board)` only changes `retracting` to `drawing`; it is a no-op in boundary mode. `releaseSpace(board)` starts retraction only when a trail or draw motion exists. Pass `spaceHeld` from `GameController._fixedStep()` on every `advancePlayer` call, remove the post-closure `BoardEngine.pressSpace(board)` call, and never call `clearInput()` for an ordinary closure.

- [ ] **Step 4: Run movement and controller tests and confirm GREEN**

Run both commands from Step 2. Expected: all existing fractional retraction tests and new held-Space tests pass.

- [ ] **Step 5: Commit the input fix**

```bash
git add src/BoardEngine.js src/GameController.qml tests/tst_BoardEngine.qml tests/tst_GameController.qml
git commit -m "fix: preserve held Space across claims"
```

---

### Task 3: Boss-Aware Fill and Deterministic Gals Panic Simulation

**Files:**
- Create: `src/GalsPanicEngine.js`
- Modify: `src/BoardEngine.js`
- Modify: `tests/tst_BoardEngine.qml`
- Create: `tests/tst_GalsPanicEngine.qml`

**Interfaces:**
- Consumes: `BoardEngine.UNCLAIMED`, `BoardEngine.TRAIL`, `BoardEngine.cellAt(board,x,y)`, `BoardEngine.playerPosition(board)`, and round profiles from Task 1.
- Produces: `BoardEngine.resolveClosure(board, boss, minorEnemies)` returning `{claimed, ratio, removedEnemies, newlyClaimed}`; `GalsPanicEngine.createStage(board, round)`; `GalsPanicEngine.advance(board, stage, dtMs, playerPosition)` returning `{hit, reason, emitted, sound, status}`.

- [ ] **Step 1: Write failing boss-component and simulation tests**

Add a closure fixture with a smaller boss-containing component and verify it remains unclaimed while the larger boss-free component is claimed. Verify a minor in the claimed component is removed in place and `newlyClaimed` contains its cell.

Create `tests/tst_GalsPanicEngine.qml` with these core cases:

```qml
import QtQuick
import QtTest
import "../src/BoardEngine.js" as BoardEngine
import "../src/GalsPanicEngine.js" as GalsPanicEngine

TestCase {
  name: "GalsPanicEngine"

  function roundFixture(profile) {
    return { minorEnemies: 2, bossProfile: profile, bossSpeed: 7,
      minorSpeed: 8, attackIntervalMs: 3000, itemIntervalMs: 15000 }
  }

  function test_stage_contains_one_boss_and_diagonal_minors() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    verify(stage.boss !== null)
    compare(stage.minors.length, 2)
    verify(Math.abs(stage.boss.vx) > 0.1 && Math.abs(stage.boss.vy) > 0.1)
    for (let index = 0; index < stage.minors.length; index++)
      verify(Math.abs(stage.minors[index].vx) > 0.1 && Math.abs(stage.minors[index].vy) > 0.1)
  }

  function test_large_step_cannot_cross_claimed_or_trail_cells() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    for (let y = 1; y < 23; y++) BoardEngine.setCellForTest(board, 20, y, BoardEngine.CLAIMED)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    stage.boss.x = 18; stage.boss.y = 12; stage.boss.vx = 0.8; stage.boss.vy = 0.6
    GalsPanicEngine.advance(board, stage, 2000, { x: 0, y: 12 })
    verify(stage.boss.x < 20)
    compare(BoardEngine.cellAt(board, Math.round(stage.boss.x), Math.round(stage.boss.y)), BoardEngine.UNCLAIMED)
  }

  function test_same_round_seed_replays_same_motion() {
    const boardA = BoardEngine.createBoard(40, 24, 0, 12)
    const boardB = BoardEngine.createBoard(40, 24, 0, 12)
    const stageA = GalsPanicEngine.createStage(boardA, roundFixture("cross"))
    const stageB = GalsPanicEngine.createStage(boardB, roundFixture("cross"))
    GalsPanicEngine.advance(boardA, stageA, 1750, { x: 0, y: 12 })
    GalsPanicEngine.advance(boardB, stageB, 1750, { x: 0, y: 12 })
    compare(JSON.stringify(stageA), JSON.stringify(stageB))
  }
}
```

- [ ] **Step 2: Run engine tests and confirm RED**

```bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -import . -o -,txt
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GalsPanicEngine.qml -import . -o -,txt
```

Expected: missing `GalsPanicEngine.js`, old largest-component retention, and missing `newlyClaimed` fail.

- [ ] **Step 3: Implement boss-aware closure**

After flood-fill component discovery, choose the retained component by rounded boss cell:

```javascript
var retainedIndex = componentContaining(components, Math.round(boss.x), Math.round(boss.y))
if (retainedIndex < 0) retainedIndex = largestComponentIndex(components)
```

Return the sparse numeric-key map `newlyClaimed`, mutate `minorEnemies` in place, and never remove the boss. Keep trail-to-claimed conversion and boundary rebuilding unchanged.

- [ ] **Step 4: Implement deterministic diagonal simulation**

In `GalsPanicEngine.js`, define stage state exactly as:

```javascript
{
  boss: { kind: "boss", x, y, vx, vy, speed, redirectMs, seed },
  minors: [{ kind: "minor", x, y, vx, vy, speed, redirectMs, seed }],
  projectiles: [],
  item: null,
  effects: { enemySlowMs: 0, enemyFreezeMs: 0, playerSpeedMs: 0, playerSlowMs: 0 },
  attackElapsedMs: 0,
  itemElapsedMs: 0,
  itemSequence: 0,
  attackSequence: 0,
  minorCap: round.minorEnemies + 2,
  profile: round.bossProfile,
  attackIntervalMs: round.attackIntervalMs,
  itemIntervalMs: round.itemIntervalMs
}
```

Use normalized non-axis-aligned initial vectors, seeded redirect choices, and movement substeps no longer than `0.25` logical cells. Reflect the blocked axis when the next rounded cell is not `UNCLAIMED`; if both axes are blocked, reverse both. Test `TRAIL` before reflection so contact returns a hit instead of allowing traversal.

- [ ] **Step 5: Run focused tests and confirm GREEN**

Run both commands from Step 2. Expected: all board and new simulation tests pass.

- [ ] **Step 6: Commit simulation core**

```bash
git add src/BoardEngine.js src/GalsPanicEngine.js tests/tst_BoardEngine.qml tests/tst_GalsPanicEngine.qml
git commit -m "feat: add Gals Panic stage simulation"
```

---

### Task 4: Boss Attacks, Capture Items, and Controller Integration

**Files:**
- Modify: `src/GalsPanicEngine.js`
- Modify: `src/GameController.qml`
- Modify: `tests/tst_GalsPanicEngine.qml`
- Modify: `tests/tst_GameController.qml`

**Interfaces:**
- Consumes: `stage` and `advance()` from Task 3, `closure.newlyClaimed`, and Task 1 round profiles.
- Produces: controller properties `stage`, `boss`, `minorEnemies`, `projectiles`, `fieldItem`, and `activeEffects`; `GalsPanicEngine.resolveCapture(stage,newlyClaimed,width)` returning `{removedMinors, itemEffect}`.

- [ ] **Step 1: Write failing attack and item tests**

Cover each profile with a table-driven test that advances exactly one interval and asserts projectile count/vector shape. Add focused tests for:

```qml
function test_aimed_attack_uses_telegraphed_player_snapshot() {
  const board = BoardEngine.createBoard(40, 24, 0, 12)
  const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
  stage.attackElapsedMs = stage.attackIntervalMs
  const result = GalsPanicEngine.advance(board, stage, 16, { x: 0, y: 12 })
  verify(result.emitted > 0)
  verify(stage.projectiles[0].vx < 0)
  verify(stage.projectiles[0].ttlMs > 0)
}

function test_projectile_trail_contact_reports_one_hit() {
  const board = BoardEngine.createBoard(40, 24, 0, 12)
  BoardEngine.setCellForTest(board, 5, 12, BoardEngine.TRAIL)
  const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
  stage.projectiles = [{ x: 4, y: 12, vx: 1, vy: 0, speed: 10, ttlMs: 1000, turnRate: 0 }]
  const result = GalsPanicEngine.advance(board, stage, 200, { x: 0, y: 12 })
  verify(result.hit)
  compare(result.reason, "projectile-trail")
}

function test_captured_item_activates_and_clears_slot() {
  const stage = { item: { kind: "time", x: 3, y: 4 }, minors: [], effects: ({}) }
  const captured = ({})
  captured[4 * 40 + 3] = true
  const result = GalsPanicEngine.resolveCapture(stage, captured, 40)
  compare(result.itemEffect, "time")
  compare(stage.item, null)
}
```

In controller tests, assert `TIME +10` increases `secondsRemaining` but not above 190, freeze prevents boss movement for its duration, slow scales enemy motion only, speed scales player and retraction together, and one hazard frame subtracts one life.

- [ ] **Step 2: Run focused tests and confirm RED**

```bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GalsPanicEngine.qml -import . -o -,txt
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GameController.qml -import . -o -,txt
```

Expected: profiles do not emit, item functions are absent, and the controller still owns `primaryEnemies`/`sparks`.

- [ ] **Step 3: Implement stage attacks and capture items**

Implement the ten profile names from Task 1 with a fixed `650` ms telegraph and this exact attack map:

| Profile | Emission |
|---|---|
| `aimed` | one player-snapshot shot, speed 9 cells/s, lifetime 6000 ms |
| `spread` | two player-snapshot shots at -12 degrees and +12 degrees, speed 8.5, lifetime 6000 ms |
| `cross` | four cardinal shots, speed 8, lifetime 6500 ms |
| `homing` | one player-snapshot shot, speed 7.5, lifetime 7000 ms, turn cap 0.65 rad/s |
| `slow-field` | one field launched toward the player, speed 5, radius 2.5 cells, lifetime 3500 ms; contact applies `playerSlowMs = 2500` rather than life loss |
| `x-burst` | four diagonal shots, speed 8.5, lifetime 6500 ms |
| `spawn-aimed` | spawn one minor up to `round.minorEnemies + 2`, then emit one aimed shot |
| `cross-aimed` | alternate cardinal cross and aimed shot per attack sequence |
| `x-homing` | alternate diagonal X and limited-homing shot per attack sequence |
| `rotation` | rotate aimed, spread, cross, X, and limited-homing in that order |

Normal projectiles cost one life on player/trail contact. A slow field is visibly distinct and applies a `0.70` player-speed multiplier while active. Substep projectiles at no more than `0.25` cells, decrement fixed lifetimes, and remove expired/off-board shots.

Spawn one of `time`, `enemy-slow`, `enemy-freeze`, or `player-speed` every `itemIntervalMs` by deterministic sequence. `resolveCapture` activates an item only when `newlyClaimed[y * width + x]` is true. Use durations `5000`, `5000`, and `4000` ms for slow, freeze, and player speed; time adds ten seconds. `enemy-slow` uses a `0.60` movement multiplier, freeze uses `0`, player speed uses `1.25`, and a hostile slow field uses `0.70` for `2500` ms. Multiply the two player effects only when both are active and cap the combined player multiplier at `1.25`.

- [ ] **Step 4: Replace controller legacy hazard orchestration**

Import `GalsPanicEngine.js`, replace `primaryEnemies` and `sparks` with one `stage` plus read-only projections:

```qml
property var stage: null
readonly property var boss: stage ? stage.boss : null
readonly property var minorEnemies: stage ? stage.minors : []
readonly property var projectiles: stage ? stage.projectiles : []
readonly property var fieldItem: stage ? stage.item : null
readonly property var activeEffects: stage ? stage.effects : ({})
```

Create the stage in `_createRoundInstance()`. On closure call `BoardEngine.resolveClosure(board, stage.boss, stage.minors)`, then `GalsPanicEngine.resolveCapture(stage, closure.newlyClaimed, board.width)`. Apply time immediately, derive player speed from the capped effect multiplier, and pass current player position to `GalsPanicEngine.advance()` once per fixed step. Route every returned damaging hit through the existing guarded `_loseLife(false)` path; apply a returned `player-slow` status without losing a life.

- [ ] **Step 5: Run focused tests and confirm GREEN**

Run both commands from Step 2. Expected: all profile, item, timer, and one-life tests pass.

- [ ] **Step 6: Commit gameplay integration**

```bash
git add src/GalsPanicEngine.js src/GameController.qml tests/tst_GalsPanicEngine.qml tests/tst_GameController.qml
git commit -m "feat: integrate Gals Panic attacks and items"
```

---

### Task 5: DHH Player Avatar and New Hazard Presentation

**Files:**
- Modify: `src/GameCanvas.qml`
- Modify: `src/AudioBus.qml`
- Modify: `tools/generate_audio.py`
- Create: `assets/audio/attack.wav`
- Create: `assets/audio/item.wav`
- Modify: `tests/tst_GameCanvas.qml`
- Modify: `tests/tst_Campaign.qml`
- Modify: `tests/tst_PatronBios.qml`

**Interfaces:**
- Consumes: controller render properties from Task 4 and bundled `assets/portraits/dhh.png`.
- Produces: `GameCanvas.playerVisualCells === 2.0`, `playerAvatarFrame`, distinct boss/minor/projectile/item rendering, and `attack`/`item` audio cues.

- [ ] **Step 1: Write failing presentation tests**

Extend the GameCanvas test controller stub with `boss`, `minorEnemies`, `projectiles`, `fieldItem`, and `activeEffects`. Add:

```qml
function test_player_marker_is_dhh_avatar_with_two_cell_visual() {
  const gameCanvas = createTemporaryObject(subject, this)
  compare(gameCanvas.playerVisualCells, 2.0)
  const avatar = findChild(gameCanvas, "playerAvatarFrame")
  verify(avatar !== null)
  verify(avatar.visible)
  verify(String(avatar.avatarSource).endsWith("/assets/portraits/dhh.png"))
}
```

Add an audio-generation test command in the task report that verifies both new files are mono, signed 16-bit PCM, 44.1 kHz, and non-empty.

- [ ] **Step 2: Run the canvas test and confirm RED**

```bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GameCanvas.qml -import . -o -,txt
```

Expected: missing render properties and `playerAvatarFrame` fail.

- [ ] **Step 3: Implement code-native hazard rendering and avatar overlay**

Remove the legacy primary circle, Sparx diamond, and square player drawing. Draw the boss as the largest animated outline, minors as smaller distinct polygons, projectiles according to profile shape, and items with short English glyphs (`+10`, `SLOW`, `FREEZE`, `SPEED`).

Overlay the DHH marker above the Canvas using a clipped circular `Rectangle`:

```qml
readonly property real playerVisualCells: 2.0

Rectangle {
  id: playerAvatarFrame
  objectName: "playerAvatarFrame"
  property url avatarSource: Qt.resolvedUrl("../assets/portraits/dhh.png")
  width: canvas.width / Math.max(1, controller.board.width) * root.playerVisualCells
  height: width
  radius: width / 2
  clip: true
  border.width: Math.max(1, width * 0.10)
  border.color: controller.board.mode === "retracting" ? Theme.urgent : Theme.signal
  visible: !!controller.board
  Image { anchors.fill: parent; source: parent.avatarSource; fillMode: Image.PreserveAspectCrop }
}
```

Increment a private `_frameRevision` integer in the existing controller `onFrameChanged` connection, reference that integer in the avatar-position binding, bind `x` and `y` to `renderedPlayer(board)`, and center the frame on that logical position. This forces nested JavaScript motion mutations to update the QML overlay while keeping the one-cell collision model exclusively in the engines.

- [ ] **Step 4: Add original attack and item cues**

Add deterministic cue definitions to `tools/generate_audio.py`:

```python
"attack.wav": [(310, 0.04), (465, 0.06)],
"item.wav": [(660, 0.05), (990, 0.10)],
```

Run `python3 tools/generate_audio.py`, add two `ManagedEffect` objects in `AudioBus.qml`, include them in `stopAll()`, and map `attack` and `item` in `play(name)`.

- [ ] **Step 5: Run presentation and asset checks and confirm GREEN**

```bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GameCanvas.qml -import . -o -,txt
python3 - <<'PY'
import wave
for path in ("assets/audio/attack.wav", "assets/audio/item.wav"):
    with wave.open(path, "rb") as audio:
        assert audio.getnchannels() == 1
        assert audio.getsampwidth() == 2
        assert audio.getframerate() == 44100
        assert audio.getnframes() > 0
PY
```

Expected: QML test passes and the Python check exits zero.

- [ ] **Step 6: Commit presentation**

```bash
git add src/GameCanvas.qml src/AudioBus.qml tools/generate_audio.py assets/audio/attack.wav assets/audio/item.wav tests/tst_GameCanvas.qml tests/tst_Campaign.qml tests/tst_PatronBios.qml
git commit -m "feat: present Gals Panic hazards and DHH marker"
```

---

### Task 6: Documentation, Full Verification, and Installed Playtest

**Files:**
- Modify: `README.md`
- Modify: `docs/qa/fidelity-ledger.md`
- Modify: `preview.webp` only from a fresh accepted live capture
- Test: `tests/`

**Interfaces:**
- Consumes: completed Tasks 1–5.
- Produces: locally installed source parity, full automated evidence, responsive live gameplay evidence, and updated public rules.

- [ ] **Step 1: Update public documentation before final verification**

Change README gameplay text to say 80%, boss-containing area retention, boss/minor/projectile hazards, capture items, DHH marker, and held-Space boundary chaining. Remove every reference to 95%, largest-component retention, primary-enemy-only play, and boundary Sparx.

- [ ] **Step 2: Run the complete automated suite**

```bash
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests -import . -o -,txt
/usr/lib/qt6/bin/qmllint -I /usr/share/omarchy/shell BarWidget.qml OmarchPanic.qml src/*.qml
omarchy plugin validate .
git diff --check
```

Expected: every QML test passes, qmllint exits zero apart from already documented dynamic Quickshell resolution warnings, plugin validation passes, and the diff check is clean.

- [ ] **Step 3: Install exact working-tree content and verify parity**

Use the existing user-level Omarchy plugin workflow to replace the installed `io.github.mrai.omarch-panic` tree, rescan, enable, and summon it. Compare sorted SHA-256 manifests of repository runtime files and installed runtime files; exclude `.git`, `.superpowers`, `docs`, `tests`, and worktree-only reports from both manifests. Expected: no checksum difference.

- [ ] **Step 4: Perform focused live gameplay QA**

In the installed 1200×750 window, verify:

- DHH's face visibly follows the logical player without obscuring the trail.
- Holding Space through two closures never requires another Space press; changing only the arrow direction recovers from a blocked edge.
- The boss and every minor stay in unclaimed territory and visibly use diagonal movement.
- A minor enclosed in a claimed box disappears while the boss-containing component remains active.
- At least one boss shot hits the active line and deducts exactly one life.
- A captured item activates its named effect and expires visibly.
- The round clears at 80%, and the result screen contains no `CLAIMED ##%` line.
- Pause/focus loss clears held inputs; close, hide, reopen, and native close remain clean.

Capture a representative production frame after the DHH marker, boss, minor, projectile, and live HUD are simultaneously visible. Update `preview.webp` only if the capture is visually clearer and accurately represents the shipped state.

- [ ] **Step 5: Record evidence and rerun only invalidated checks**

Append exact command results, live window dimensions, interaction outcomes, capture path, and installed checksum result to `docs/qa/fidelity-ledger.md`. If live QA finds a defect, add one focused regression, fix it, and rerun that test plus the directly affected lint/validation check.

- [ ] **Step 6: Commit release evidence**

```bash
git add README.md docs/qa/fidelity-ledger.md preview.webp
git commit -m "docs: package Gals Panic gameplay revision"
```

Omit `preview.webp` from `git add` when the existing preview remains the more accurate image.
