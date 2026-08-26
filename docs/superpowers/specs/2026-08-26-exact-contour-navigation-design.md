# Exact Contour Navigation Design

**Date:** 2026-08-26  
**Status:** Approved design direction  
**Scope:** Boundary navigation, boundary rendering, boundary hazards, and the transitions into and out of an active claim trail

## Problem

The current board has two incompatible representations of the same boundary:

- `GameCanvas.qml` renders the interfaces between `CLAIMED` and `UNCLAIMED` cells as grid-edge segments.
- `BoardEngine.js` moves the player between selected `CLAIMED` cell centers and then visually projects those positions toward the rendered contour.

That projection discards topological identity. Concave notches and checkerboard vertices can map multiple claimed cells to the same visual point, and a movement chord between projected anchors is not guaranteed to be a real exposed boundary segment. Filtering "unsafe" claimed cells cannot solve this: it creates new dead ends while leaving other aliases possible.

## Goals

1. Boundary-mode movement follows exactly the contour visible to the player.
2. The player cannot enter claimed interiors, switch across a point-only diagonal contact, or become stranded on a boundary.
3. Every navigable boundary component is a closed cycle with a valid successor and predecessor at every topological position.
4. Rendering, player movement, and boundary hazards use one canonical contour source.
5. Existing Gals Panic behavior remains intact: cell-based trail claiming, enemy retention, 1.5x retraction, trail collision, and controller-owned held-Space chaining.
6. The correction is verified over generated topology families, not only the reported screenshots.

## Non-goals

- Changing the 80% round-clear condition, difficulty, enemy behavior, portraits, copy, or campaign flow.
- Replacing the established cell-based capture and flood-fill model with a continuous polygon-fill engine.
- Making decorative outer-frame edges navigable when they do not separate an in-bounds claimed cell from an in-bounds unclaimed cell.

## Selected approach

Use an **exact contour graph for boundary movement while retaining the existing cell trail and capture model**.

The rejected alternatives are:

- A fully geometric trail/capture rewrite. It would also replace trail occupancy, collision, closure, enemy removal, and retraction contracts, creating unnecessary regression risk.
- A doubled-resolution lattice. It changes coordinate encoding but does not itself resolve checkerboard connectivity or establish a shared source of truth.

## Canonical contour model

### Exposed edges

`BoardEngine` becomes the owner of contour extraction. For every horizontal or vertical grid edge, emit one canonical unit segment only when its two in-bounds adjacent cells are exactly one `CLAIMED` and one `UNCLAIMED` cell. Orient the segment so the unclaimed face is consistently on the same side.

Each segment records:

- a stable edge key derived from its integer endpoints;
- its start and end grid vertices;
- its cardinal tangent direction;
- the adjacent claimed and unclaimed cell indices;
- topological start and end port identifiers.

Canvas no longer independently derives boundary segments from board cells. It paints the canonical segments supplied by `BoardEngine`.

### Ports and checkerboard vertices

A geometric grid vertex is not always one topological junction. In the two checkerboard 2x2 patterns, four exposed half-edges touch at one coordinate while the two unclaimed quadrants are only diagonally adjacent under the board's four-neighbor connectivity.

Those degree-four geometric vertices are split into two co-located topological ports. Half-edges are paired by keeping the same unclaimed face on the contour side. The player and sparks retain the port identity even though both ports render at the same pixel coordinate. Crossing from one diagonal contour to the other is therefore impossible.

For every emitted port:

- exactly one contour half-edge enters;
- exactly one contour half-edge leaves;
- successor and predecessor preserve the same four-connected unclaimed face.

Walking successors must partition all emitted half-edges into closed cycles without duplicates or dead ends.

### Board boundary state

Boundary-mode player state stores contour identity rather than a claimed-cell coordinate:

```text
boundaryPosition = {
  edgeKey,
  portFrom,
  portTo,
  offset
}
```

`offset` is clamped to `[0, 1]` along the exact unit segment. Geometric position is derived from the segment endpoints and offset. At a vertex, `portFrom`/`portTo` disambiguates co-located checkerboard paths.

`board.player` remains the public geometric position consumed by presentation and projectile aiming. Cell consumers receive an explicit conversion helper instead of assuming that every boundary coordinate is a cell center.

## Boundary movement

An arrow input may advance only along an incident contour half-edge whose tangent matches the requested cardinal direction. Motion is integrated along real contour segments; it never interpolates a chord between aliased cell anchors.

At a corner, motion reaches the exact vertex and continues only when the next contour tangent matches the active arrow input. An unsupported direction leaves the player stationary at a valid contour position. Because every port has a successor and predecessor, this is an input-direction stop, never a topological trap.

Direction changes continue to honor the current segment before selecting the next segment, preserving the existing smooth fixed-step behavior and preventing jitter from mid-segment key changes.

## Starting a trail

Cell-based trail motion begins at the midpoint of an exposed contour edge, because that midpoint connects to the adjacent unclaimed cell center with one straight half-cell segment normal to the boundary.

When Space is held and the requested arrow points from the active contour edge into its unclaimed face:

1. If the player is between contour checkpoints, finish the current contour subsegment to the compatible exposed-edge midpoint. The held intent remains latched; Space does not need to be pressed again.
2. Save the complete origin contour state, including edge and port identity.
3. Traverse the explicit start connector from the edge midpoint to the adjacent unclaimed cell center.
4. Continue with the existing orthogonal cell-center `TRAIL` movement.

The maximum alignment travel is half a cell and remains part of continuous motion. It must not teleport, reverse, or enter a claimed cell. A corner chooses only an adjacent exposed edge whose unclaimed face matches the requested inward direction; otherwise the input is blocked at the valid contour position.

## Closing and retracting a trail

When the next draw step would enter claimed territory, the draw ends at the midpoint of the exact interface edge between the last trail cell and the adjacent claimed cell. The final connector is a straight half-cell segment; the player never moves to the claimed cell center.

Closure then:

1. resolves the existing trail cells and four-neighbor flood fill;
2. retains the component containing the boss, or the existing deterministic fallback;
3. rebuilds the canonical contour graph once;
4. rebinds the player to the rebuilt edge/port adjacent to the retained unclaimed component at the closure endpoint;
5. clears trail state while preserving controller-owned `spaceHeld` and active direction.

If the held direction is valid on the rebuilt contour, boundary travel continues immediately. If it points into the retained unclaimed face, a subsequent cut begins without another Space transition.

Space release during the start connector, cell trail, or final connector reverses the exact active geometry. Retraction walks connector and trail history at 1.5 times normal distance and restores the saved origin edge, offset, and port exactly. Pressing Space again while retracting resumes from the current fractional position without a jump.

## Hazards and collision

- Boundary sparks traverse the same ordered contour cycles used by the player; the current depth-first walk over boundary cells is removed.
- Active trail cells remain the authoritative broad-phase collision representation for enemies and projectiles.
- The start/final connector and fractional active trail motion are included in narrow-phase segment-distance collision checks so half-cell transitions cannot create immunity gaps.
- Boundary player collision uses the derived geometric position, while cell lookups use an explicit containing/adjacent-cell conversion appropriate to the caller.

## Rendering

- `GameCanvas` receives canonical contour segments from the engine and renders each exactly once.
- The boundary player position is rendered directly from contour geometry; `boundaryContourAnchor`, `lastBoundaryMotion`, and claimed-cell projection are removed.
- Trail rendering includes the saved connector, committed trail cells, and fractional active segment in one continuous path.
- Static topology caching is invalidated only when closure changes the board/contour revision. Dynamic player and trail motion continue on the existing frame animation path.

## Initialization and migration

`createBoard` maps the configured border start cell to the midpoint of the nearest exposed contour edge on that side. For the production left-side start, this is the claimed/unclaimed interface immediately inside the decorative border. Test helpers that construct board shapes must rebuild contour topology before boundary movement.

The obsolete cell-boundary APIs are removed rather than retained as a fallback:

- `boundaryContourAnchor`
- `isNavigableBoundaryCell`
- `boundaryTravelTarget`
- depth-first `rebuildBoundaryPath` semantics
- `lastBoundaryMotion` projection state

No compatibility path may silently return to claimed-cell navigation.

## Required invariants and automated verification

### Local topology exhaustiveness

Exhaust all 16 binary 2x2 vertex patterns and assert:

- emitted edges equal the exact in-bounds claimed/unclaimed interfaces;
- every virtual port has degree two;
- checkerboards create two co-located ports with no cross-pairing;
- no emitted edge enters a claimed cell interior.

### Generated-board exhaustiveness

Exhaust all 512 framed 3x3 interior masks and, separately, all four-connected retained-unclaimed masks used by closure. Assert:

- every canonical edge is rendered exactly once;
- successor and predecessor walks close in both directions;
- all edges belong to exactly one cycle;
- all interpolated boundary positions lie on an emitted segment;
- every contour position plus each cardinal input either follows an incident edge, starts a valid inward cut with Space, or remains safely blocked.

### Transition matrix

Test start connector, cell motion, final connector, release, repress, and retraction at progress values `0`, epsilon, `0.5`, `1 - epsilon`, and `1`. Assert continuous coordinates, exact restoration, no duplicate trail cell, and no teleport.

Test closure from all four directions with either side retained by the boss. The rebuilt player state must always reference an existing contour edge and correct port.

### Integration regression

- Held Space through boundary travel, a concave corner, closure, and a second cut.
- Player/trail hit removes exactly one life.
- Sparks remain on canonical contour cycles.
- GameCanvas contour/player geometry matches engine coordinates.
- BoardEngine, GameController, GameCanvas, and GalsPanicEngine suites pass.
- `qmllint`, plugin validation, install parity, and live repeated-claim QA pass.

## Acceptance criteria

The correction is accepted only when:

1. the exhaustive topology suites pass with zero dead ends, cross-pairings, duplicate edges, or off-contour positions;
2. all existing game tests pass without weakening their assertions;
3. repeated live claims produce concave and diagonal-contact shapes without trapping or claimed-area entry;
4. movement remains visually smooth and held Space works continuously;
5. the installed plugin exactly matches the verified workspace build.

## Risks and mitigations

- **Coordinate migration risk:** isolate conversions behind named helpers and eliminate implicit rounding at boundary consumers.
- **Checkerboard ambiguity:** retain port identity in state; coordinates alone are never used to choose a successor.
- **Connector regression:** cover every fractional transition state and reverse it with the same geometric history.
- **Renderer divergence:** engine owns contour segments; Canvas is a consumer only.
- **Performance:** rebuild contours only after topology changes, cache ordered cycles, and keep per-frame movement O(1).

