# Dynamic Render Integrity Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ensure every live game entity visibly follows its authoritative simulation state without per-frame delegate reconstruction, then re-audit gameplay and rendering boundaries for regressions.

**Architecture:** `GameController` and `GalsPanicEngine` remain authoritative for simulation. `GameCanvas` keeps stable Qt Quick delegates, but delegates resolve the current controller array entry on every frame instead of retaining a `Repeater.modelData` value snapshot. Membership snapshots drive only delegate counts; frame revision drives positions, headings, visibility, and effect presentation.

**Tech Stack:** Qt 6.11 QML/Qt Quick, JavaScript engine modules, QtTest `qmltestrunner`, Omarchy Quattro shell plugin.

**Spec:** `docs/superpowers/specs/2026-08-27-life-resume-and-smoothness-design.md` plus the current user acceptance request covering exhaustive error review, root-cause correction, reverse review, code checks, and installed gameplay testing.

## Global Constraints

- Preserve the deterministic 60 Hz simulation and authoritative collision positions.
- Do not return to a full-surface per-frame dynamic Canvas repaint.
- Do not recreate existing boss, minor, or projectile delegates merely because a projectile is added or removed.
- The visible trail endpoint, player, bosses, minors, projectiles, telegraph, items, and timed-effect presentation must consume current-frame state.
- Preserve unrelated working-tree changes and do not commit unless the user requests it.
- Do not generate or send verification video files.

---

### Task 1: Reproduce and locate every stale dynamic binding

**Files:**
- Modify: `tests/tst_GameCanvas.qml`
- Inspect: `src/GameCanvas.qml`, `src/GameController.qml`, `src/GalsPanicEngine.js`

**Interfaces:**
- Consumes: `GameController.frameChanged()`, `GameController.advance(milliseconds)`, `GameCanvas._frameRevision`.
- Produces: failing integration tests that compare authoritative enemy/projectile coordinates with visible delegate coordinates.

- [ ] Add a real-controller test proving a minor's visible coordinates change when `GameController.advance()` moves the minor.
- [ ] Add a projectile test proving visible position and homing heading follow in-place shot mutations.
- [ ] Extend the long-frame test to assert boss, minor, and projectile positions independently rather than only object identity.
- [ ] Run `tst_GameCanvas.qml` and confirm failures are stale delegate values, not setup errors.

### Task 2: Replace value-snapshot delegates with live indexed delegates

**Files:**
- Modify: `src/GameCanvas.qml`
- Test: `tests/tst_GameCanvas.qml`

**Interfaces:**
- Consumes: `controller.minorEnemies[index]`, `controller.projectiles[index]`, `_frameRevision`.
- Produces: stable count-based delegates whose `enemy` or `shot` value is resolved afresh for every rendered frame.

- [ ] Change minor and projectile Repeaters to count-based membership models.
- [ ] Bind each delegate to the current controller array entry using both its index and `_frameRevision`.
- [ ] Make position, heading, kind, visibility, and effect-dependent color read current-frame state.
- [ ] Run the focused test and verify all new movement assertions pass while object identity remains stable.

### Task 3: Audit dynamic membership and non-positional state

**Files:**
- Modify: `src/GameController.qml`, `src/GameCanvas.qml`
- Test: `tests/tst_GameCanvas.qml`, `tests/tst_GameController.qml`

**Interfaces:**
- Consumes: `_stageRevision`, stage boss/minor/projectile/item/effect mutations.
- Produces: current boss presence, array membership, field-item visibility, telegraph state, and timed-effect presentation.

- [ ] Add failing tests for minor/projectile addition and removal at the first, middle, and last indexes.
- [ ] Add failing tests for field-item spawn/removal and effect-color changes after in-place stage mutation.
- [ ] Add `_stageRevision` dependencies where a stage member can change identity without replacing `stage`.
- [ ] Verify every projectile visual kind updates position and orientation without recreating unrelated delegates.

### Task 4: Re-audit gameplay and long-running frame behavior

**Files:**
- Inspect/modify only if a failing behavior is found: `src/BoardEngine.js`, `src/GalsPanicEngine.js`, `src/GameController.qml`, `src/GameCanvas.qml`, `src/RoundData.js`
- Test: corresponding `tests/tst_*.qml`

**Interfaces:**
- Consumes: movement input, active trail/retraction, enemy steering, attack emission, collisions, item effects, lifecycle transitions.
- Produces: regression evidence for all affected game boundaries.

- [ ] Exercise long held movement, rapid turns, corners, retraction/repress, closure, death/resume, and timeout.
- [ ] Exercise boss and minor motion before/during/after attacks, projectile load, spawn/capture/removal, freeze/slow expiry, and retry.
- [ ] Exercise 600+ rendered frames with repeated membership churn and confirm bounded delegate counts, current coordinates, and no stuck visual state.
- [ ] Review every current diff hunk for shared-state, stale-binding, bounds, null, timing, collision, and allocation risks; add a failing regression before any new production correction.

### Task 5: Verify source, installation, and live gameplay

**Files:**
- Verify: all changed source and tests
- Install: `~/.config/omarchy/plugins/io.github.mrai.omarch-panic/`

**Interfaces:**
- Consumes: verified repository runtime.
- Produces: checksum-identical installed runtime and live acceptance evidence.

- [ ] Run focused suites, the complete suite, QML lint, plugin validation, and `git diff --check`.
- [ ] Re-read the complete diff and repeat the dynamic-state risk checklist after correction.
- [ ] When naturally unlocked, synchronize runtime files, prove sorted checksum parity, and restart the shell.
- [ ] Run the complete suite against installed `src` and perform direct live gameplay covering enemy motion, long trail following, and missile emission without generating video.
- [ ] Inspect runtime logs for QML errors, binding loops, type errors, and stale plugin instances; report completion only if every gate passes.
