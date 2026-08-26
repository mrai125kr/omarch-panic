# Task 5 Report: Canonical Sparks, Connector Collision, and Held Space

## Outcome

- Removed the DFS boundary-cell spark path implementation and every production `rebuildBoundaryPath` call site.
- Spark state now uses `cycleIndex`, `segmentIndex`, `offset`, `direction`, and `speed`, and advances through canonical contour successor/predecessor links in both directions.
- Enemy and projectile collision checks now test geometric distance to every active trail segment, including partial start/final connectors, with trail contact taking priority over player contact.
- Round setup explicitly refreshes the canonical contour. Closure continues to preserve controller-owned `spaceHeld` and held direction state, allowing canonical boundary travel and a second cut without another Space press.
- Preserved the existing one-hit/one-life guard unchanged.

## Files

- `src/BoardEngine.js`
- `src/GalsPanicEngine.js`
- `src/GameController.qml`
- `tests/tst_BoardEngine.qml`
- `tests/tst_GalsPanicEngine.qml`
- `tests/tst_GameController.qml`
- `.superpowers/sdd/2026-08-26-exact-contour-navigation/task-5-report.md`

## TDD evidence

### RED

After adding the canonical spark, start-connector, and held-Space coverage:

```text
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -import . -o -,txt
Totals: 38 passed, 2 failed
- canonical spark traversal lacked segmentIndex state
- canonical spark/player collision was absent

QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GalsPanicEngine.qml -import . -o -,txt
Totals: 32 passed, 2 failed
- enemy start-connector contact returned boss-player instead of boss-trail
- projectile start-connector contact returned projectile-player instead of projectile-trail

QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GameController.qml -import . -o -,txt
Totals: 38 passed, 2 failed
- held-Space closure scenario retained an obsolete projected-position assertion
- existing speed test retained an obsolete cell-center displacement assumption
```

The held-Space scenario was strengthened during GREEN to require a genuinely concave rebuilt contour and canonical-segment-derived travel/cut directions.

### GREEN: focused affected suites

Exact commands:

```bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_BoardEngine.qml -import . -o -,txt
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GalsPanicEngine.qml -import . -o -,txt
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_GameController.qml -import . -o -,txt
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_ContourEngine.qml -import . -o -,txt
```

Results:

```text
BoardEngine: 40 passed, 0 failed
GalsPanicEngine: 34 passed, 0 failed
GameController: 40 passed, 0 failed
ContourEngine: 5 passed, 0 failed
```

### GREEN: full suite

```bash
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests -import . -o -,txt
```

Result: `170 passed, 0 failed, 0 skipped` (exit 0). The offscreen environment emitted expected unavailable PipeWire/PulseAudio warnings in `AudioBus`; tests passed.

Additional check: `git diff --check` passed with no output.

## Self-review

- Spark traversal is bounded to the selected canonical cycle and rebinds to that cycle's first segment if a contour rebuild invalidates its previous segment reference.
- Directional stepping uses contour successor/predecessor links and retains fractional offset and configured speed; no projected or DFS navigation remains in production.
- Connector collision uses the same 0.5-unit contact radius as existing point collision and runs after the existing trail-cell broad check, before player-contact resolution.
- Slow-field projectiles retain their existing status-only collision behavior.
- Closure does not call `clearInput`; `spaceHeld` and the held direction remain controller-owned and survive ordinary closure.
- No unrelated production behavior or files were changed. Existing exact-geometry speed coverage was corrected to compare geometric displacement rather than legacy integer cell centers/internal motion objects.

## Concerns

- Two unrelated lightweight canvas/biography test fixtures still contain an unused `boundaryPaths` property in mock board literals. Production code and all production call sites are free of `boundaryPaths` and `rebuildBoundaryPath`; those unowned fixture fields do not participate in spark behavior.
- No unresolved blocker.
