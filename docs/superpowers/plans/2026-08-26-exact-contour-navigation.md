# Exact Contour Navigation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (- [ ]) syntax for tracking.

**Goal:** Replace projected claimed-cell boundary movement with an exact shared contour graph so the player cannot enter claimed notches, cross diagonal point contacts, or become trapped.

**Architecture:** Add a pure src/ContourEngine.js that extracts oriented CLAIMED/UNCLAIMED interface segments and pairs checkerboard junctions into separate closed cycles. BoardEngine owns a contour position and integrates movement directly on those segments while retaining the existing cell trail/flood-fill model through explicit start and end connectors. Canvas and sparks consume the same canonical contour arrays.

**Tech Stack:** Omarchy 4.0 / Quattro, Quickshell, Qt 6.11 QML, QML JavaScript library modules, QtTest qmltestrunner, Git.

**Spec:** docs/superpowers/specs/2026-08-26-exact-contour-navigation-design.md

## Global Constraints

- Boundary movement may use only in-bounds edges separating exactly one CLAIMED and one UNCLAIMED cell.
- A checkerboard point contact is two co-located topological ports; movement never crosses between the diagonal contours.
- Every contour half-edge has exactly one successor and one predecessor and belongs to exactly one closed cycle.
- Cell-based trail claiming, boss-component retention, enemy removal, 1.5x retraction, 80% clear, and controller-owned held Space remain unchanged.
- Renderer, player, and sparks consume the same canonical contour segments/cycles.
- No fallback may invoke boundaryContourAnchor, isNavigableBoundaryCell, boundaryTravelTarget, or depth-first boundary-cell traversal.
- All user-facing game copy remains English-only.
- The installed plugin must exactly match the verified workspace runtime.

---

## File Structure

- Create src/ContourEngine.js: pure exposed-edge extraction, successor/predecessor pairing, closed-cycle construction, interpolation, and invariant validation.
- Modify src/BoardEngine.js: contour-owned player state, exact boundary advancement, trail connectors, closure rebinding, and removal of projected-cell navigation.
- Modify src/GalsPanicEngine.js: explicit coordinate conversion for boundary collision and canonical cycles for sparks.
- Modify src/GameController.qml: initialize/rebuild contour state and preserve held input across connector/closure transitions.
- Modify src/GameCanvas.qml: render canonical contour segments and direct geometric player/trail connector positions.
- Create tests/tst_ContourEngine.qml: exhaustive 2x2 and framed 3x3 topology verification.
- Modify tests/tst_BoardEngine.qml: exact movement, connector, closure, and retraction matrix.
- Modify tests/tst_GameCanvas.qml: engine/canvas contour identity and direct player geometry.
- Modify tests/tst_GameController.qml: continuous held-Space journey through concavity, closure, and a second cut.
- Modify tests/tst_GalsPanicEngine.qml: canonical spark cycles and connector collision.
- Modify docs/qa/fidelity-ledger.md: fresh automated, installation-parity, and live QA evidence.

---

### Task 1: Canonical Contour Extraction and Cycle Invariants

**Files:**
- Create: src/ContourEngine.js
- Create: tests/tst_ContourEngine.qml

**Interfaces:**
- Consumes: ContourEngine.build(width, height, cells, claimedValue, unclaimedValue).
- Produces: an object containing segments, cycles, segmentByKey, and portsByVertex.
- Each segment contains key, x1, y1, x2, y2, dx, dy, claimedX, claimedY, unclaimedX, unclaimedY, successor, predecessor, startPort, and endPort.
- Produces: ContourEngine.position(topology, segmentIndex, offset), containsPoint(segment, point), and validate(topology).

- [ ] **Step 1: Write the failing exhaustive topology tests**

Create tests/tst_ContourEngine.qml and import ../src/ContourEngine.js. Add helpers that assert each successor/predecessor pair is inverse, every walk returns to its start within segment count steps, and every edge key appears exactly once.

Add this local-pattern loop:

~~~qml
function test_all_two_by_two_vertex_patterns_have_valid_ports() {
  for (let mask = 0; mask < 16; mask++) {
    const cells = []
    for (let bit = 0; bit < 4; bit++) cells.push((mask >> bit) & 1)
    const topology = ContourEngine.build(2, 2, cells, 1, 0)
    verify(ContourEngine.validate(topology).ok)
    assertClosed(topology)
    if (mask === 0x6 || mask === 0x9) {
      const ports = topology.portsByVertex["1,1"]
      compare(ports.length, 2)
      verify(ports[0] !== ports[1])
    }
  }
}
~~~

Add a framed-board loop for all 512 interior masks:

~~~qml
function test_all_framed_three_by_three_masks_are_closed() {
  for (let mask = 0; mask < 512; mask++) {
    const cells = new Array(25).fill(1)
    for (let y = 1; y <= 3; y++)
      for (let x = 1; x <= 3; x++)
        cells[y * 5 + x] = (mask >> ((y - 1) * 3 + x - 1)) & 1
    const topology = ContourEngine.build(5, 5, cells, 1, 0)
    verify(ContourEngine.validate(topology).ok)
    assertClosed(topology)
    for (let edge = 0; edge < topology.segments.length; edge++)
      verify(ContourEngine.containsPoint(topology.segments[edge],
        ContourEngine.position(topology, edge, 0.5)))
  }
}
~~~

- [ ] **Step 2: Run the focused test and verify RED**

Run:

~~~bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_ContourEngine.qml -import . -o -,txt
~~~

Expected: FAIL because ContourEngine.js and its exported functions do not exist.

- [ ] **Step 3: Implement deterministic exposed edges and checkerboard pairing**

Create a .pragma library module. Enumerate only vertical grid edges x=1..width-1 and horizontal grid edges y=1..height-1. Emit an edge only when the two in-bounds cells are one claimed and one unclaimed. Orient it with the unclaimed cell consistently on its left.

Use this exact turn ordering when an incoming half-edge has two outgoing candidates at a checkerboard:

~~~javascript
function turnRank(inDx, inDy, outDx, outDy) {
  var cross = inDx * outDy - inDy * outDx
  var dot = inDx * outDx + inDy * outDy
  if (cross < 0) return 0
  if (dot > 0) return 1
  if (cross > 0) return 2
  return 3
}
~~~

Pair the smallest rank, assign a distinct port id per incoming/outgoing pair, populate inverse predecessor links, and walk unvisited successors into cycles. validate() returns a descriptive failure for any missing inverse, duplicate edge, non-closing walk, or cycle mismatch.

- [ ] **Step 4: Run the Task 1 test and verify GREEN**

Expected: all 16 local patterns and all 512 framed masks PASS.

- [ ] **Step 5: Commit**

~~~bash
git add src/ContourEngine.js tests/tst_ContourEngine.qml
git commit -m "feat: add canonical contour topology"
~~~

---

### Task 2: Exact Boundary Position and Bidirectional Movement

**Files:**
- Modify: src/BoardEngine.js
- Modify: tests/tst_BoardEngine.qml

**Interfaces:**
- Consumes: ContourEngine.build and ContourEngine.position.
- Produces: BoardEngine.rebuildContour(board), setBoundaryPositionForTest(board, segmentIndex, offset), boundaryStateIsValid(board), pointIsOnContour(board, point), and boundaryCycleIndex(board).
- Preserves: playerPosition(board) and advancePlayer(board, dx, dy, normalDistance, drawIntent).

- [ ] **Step 1: Write failing exact-segment and checkerboard tests**

Build concave and checkerboard boards. Rebuild topology, place the player on every segment at offsets 0, 0.25, 0.5, 0.75, and 1, advance in each matching direction, and assert the returned position lies on a canonical segment.

Add a full-cycle test that records boundaryCycleIndex before and after walking through a checkerboard point and asserts it never changes to the diagonal cycle.

- [ ] **Step 2: Run BoardEngine tests and verify RED**

~~~bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -import . -o -,txt
~~~

Expected: FAIL on the missing contour APIs and the old projected-cell behavior.

- [ ] **Step 3: Replace projected-cell navigation**

Import ContourEngine.js. Add board.contour, board.boundary = { segmentIndex, offset }, and board.topologyRevision. rebuildContour builds the topology, increments the revision, and maps the configured start border cell to the nearest exposed-edge midpoint on that side.

Advance increasing offset when input matches segment dx/dy and decreasing offset for the opposite direction. At offset 1, continue only via successor. At offset 0, continue only via predecessor. Preserve edge identity at vertices.

Delete boundaryContourAnchor, isNavigableBoundaryCell, boundaryTravelTarget, lastBoundaryMotion, and every call site. Unsupported input returns direction-blocked without changing state.

- [ ] **Step 4: Run ContourEngine and BoardEngine suites and verify GREEN**

Run the Task 1 and Task 2 commands. Expected: both suites PASS.

- [ ] **Step 5: Commit**

~~~bash
git add src/BoardEngine.js tests/tst_BoardEngine.qml
git commit -m "fix: move player on exact contour edges"
~~~

---

### Task 3: Trail Connectors, Closure Rebinding, and Retraction

**Files:**
- Modify: src/BoardEngine.js
- Modify: tests/tst_BoardEngine.qml

**Interfaces:**
- Consumes: each contour segment's unclaimed cell, claimed cell, midpoint, and stable key.
- Produces: board.originBoundary, board.connector, activeTrailSegments(board).
- Preserves: board.trail as committed cell coordinates and resolveClosure result fields.

- [ ] **Step 1: Write the failing transition matrix**

For progress 0, 0.0001, 0.5, 0.9999, and 1, test Space release/repress during the start connector, trail motion, and final connector. Assert coordinate continuity, no duplicated trail cells, 1.5x reverse distance, and exact restoration of the original segment, offset, and port after full retraction.

Test closure from all four directions with the boss retaining either side. After each closure assert claimed ratio increased, boundaryStateIsValid is true, and playerPosition lies on the rebuilt contour.

- [ ] **Step 2: Run BoardEngine tests and verify RED**

Expected: FAIL because connector state, midpoint closure, exact origin restoration, and contour rebinding do not exist.

- [ ] **Step 3: Implement reversible start and final connectors**

When held Space plus input points into the current edge's unclaimed face, latch intent and complete the current contour subsegment to the compatible edge midpoint. Save the full boundary state. Move from midpoint to the adjacent unclaimed cell center on a straight half-cell connector, then commit that cell to TRAIL.

When drawing reaches claimed territory, stop at the midpoint of the exact interface edge instead of the claimed cell center. Resolve current trail cells, rebuild topology once, find the rebuilt segment by edge key and retained-unclaimed adjacency, and bind at offset 0.5.

activeTrailSegments returns the start connector, cell-center segments, and fractional active motion. Retraction walks the same history backward at 1.5 times normal distance and restores originBoundary exactly.

- [ ] **Step 4: Run BoardEngine and GalsPanicEngine suites and verify GREEN**

~~~bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -import . -o -,txt
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GalsPanicEngine.qml -import . -o -,txt
~~~

Expected: new transition tests and existing capture, enemy-removal, and retraction tests PASS.

- [ ] **Step 5: Commit**

~~~bash
git add src/BoardEngine.js tests/tst_BoardEngine.qml
git commit -m "fix: bridge contour and claim trails safely"
~~~

---

### Task 4: Shared Canvas Geometry

**Files:**
- Modify: src/GameCanvas.qml
- Modify: tests/tst_GameCanvas.qml

**Interfaces:**
- Consumes: board.contour.segments, board.topologyRevision, playerPosition, and activeTrailSegments.
- Produces: _boundarySegments copied directly from engine segment endpoints.

- [ ] **Step 1: Write failing engine/canvas identity tests**

Construct a concave checkerboard board. Compare every Canvas boundary tuple against the corresponding engine tuple and assert equal counts. Assert displayedPlayer equals BoardEngine.playerPosition directly at segment offsets 0, 0.5, and 1.

- [ ] **Step 2: Run GameCanvas tests and verify RED**

~~~bash
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GameCanvas.qml -import . -o -,txt
~~~

Expected: FAIL because Canvas independently derives boundaries and projects player anchors.

- [ ] **Step 3: Consume canonical geometry only**

Include topologyRevision in static cache invalidation. Populate _boundarySegments from board.contour.segments. Remove boundaryContourAnchor and lastBoundaryMotion interpolation. Return presentationPosition directly for displayedPlayer.

Render every activeTrailSegments entry between direct geometric coordinates. Retain trail-cell texture fills for readability without using them as the moving line geometry.

- [ ] **Step 4: Run ContourEngine, BoardEngine, and GameCanvas suites and verify GREEN**

Expected: all PASS and Canvas segment arrays exactly equal engine arrays.

- [ ] **Step 5: Commit**

~~~bash
git add src/GameCanvas.qml tests/tst_GameCanvas.qml
git commit -m "fix: render canonical contour geometry"
~~~

---

### Task 5: Sparks, Connector Collision, and Held Space

**Files:**
- Modify: src/GalsPanicEngine.js
- Modify: src/GameController.qml
- Modify: tests/tst_GalsPanicEngine.qml
- Modify: tests/tst_GameController.qml

**Interfaces:**
- Consumes: contour cycles/segments, activeTrailSegments, and geometric playerPosition.
- Produces: spark state with cycleIndex, segmentIndex, offset, direction, and speed.
- Preserves: one resolved hostile contact removes exactly one life.

- [ ] **Step 1: Write failing integration tests**

Advance each spark more than one complete cycle in both directions and assert each sampled position remains on that cycle. Intersect enemies/projectiles with a start connector at 0.5 and expect the established trail-hit reason.

Hold Space once while following a concave boundary, closing a claim, moving on the rebuilt contour, and starting a second cut. Assert spaceHeld remains true and the second trail or connector becomes active without another pressKey call.

- [ ] **Step 2: Run focused tests and verify RED**

~~~bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GalsPanicEngine.qml -import . -o -,txt
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GameController.qml -import . -o -,txt
~~~

Expected: FAIL because sparks use DFS cell paths, connector collision is absent, and controller initialization uses old path construction.

- [ ] **Step 3: Migrate hazards and orchestration**

Traverse sparks through canonical successor/predecessor links while preserving their speed. Add point-to-segment squared-distance checks for every active trail segment after the existing broad phase.

Initialize rounds with BoardEngine.rebuildContour. Keep spaceHeld controller-owned and never clear it on ordinary closure. Refresh contour references after closure without clearing active direction.

- [ ] **Step 4: Run all affected suites and verify GREEN**

Run Task 1 through Task 5 test commands. Expected: all PASS.

- [ ] **Step 5: Commit**

~~~bash
git add src/GalsPanicEngine.js src/GameController.qml tests/tst_GalsPanicEngine.qml tests/tst_GameController.qml
git commit -m "fix: integrate contour hazards and held input"
~~~

---

### Task 6: Full Verification and Installed Runtime

**Files:**
- Modify: docs/qa/fidelity-ledger.md
- Runtime sync: /home/mrai/.config/omarchy/plugins/io.github.mrai.omarch-panic/

**Interfaces:**
- Consumes: completed contour implementation and automated suites.
- Produces: fresh verification evidence and exact installed/runtime checksum parity.

- [ ] **Step 1: Run the full gate**

~~~bash
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests -import . -o -,txt
/usr/lib/qt6/bin/qmllint -I /usr/share/omarchy/shell BarWidget.qml OmarchPanic.qml src/*.qml
omarchy plugin validate .
git diff --check
~~~

Expected: all tests PASS; lint exits zero apart from documented dynamic Quickshell warnings; diff check is clean.

- [ ] **Step 2: Validate and synchronize the plugin**

After validation succeeds, synchronize the verified runtime tree to the exact installed plugin directory:

~~~bash
rsync -a --delete --exclude .git --exclude .superpowers --exclude docs --exclude tests ./ /home/mrai/.config/omarchy/plugins/io.github.mrai.omarch-panic/
~~~

Generate sorted SHA-256 manifests for repository and installed runtime trees with the same exclusions and require an empty diff before restarting the shell.

- [ ] **Step 3: Restart the shell and run adversarial live QA**

Create both reported concave notches, checkerboard point contacts, one-cell corridors, alternating turns, release/repress during outward motion, full long-trail retraction, and a closure immediately followed by a second held-Space cut.

Acceptance: no claimed-area entry, no diagonal contour crossover, no topological stranding, smooth movement, and continuous held Space.

- [ ] **Step 4: Record evidence**

Append exact test totals, lint/validation results, manifest counts and hashes, shell restart evidence, and live scenarios to docs/qa/fidelity-ledger.md. Rerun git diff --check after the documentation edit.

- [ ] **Step 5: Commit**

~~~bash
git add docs/qa/fidelity-ledger.md
git commit -m "docs: verify exact contour navigation"
~~~

## Completion Gate

- All 16 local vertex patterns and all 512 framed 3x3 masks pass.
- The full QML suite passes with no failures.
- No obsolete projected-cell navigation symbol remains in production code.
- Canvas segments exactly equal engine contour segments.
- Installed runtime checksums exactly equal repository runtime checksums.
- Live adversarial QA covers the reported shape families without entry or trapping.
