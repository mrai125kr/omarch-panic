# Task 10 Report — Patron Biographies

## Outcome

Added the exact ten approved English patron biographies to immutable round data and
all three requested reveal moments. The ending montage remains unchanged and
uncluttered.

## Changes

- `src/RoundData.js` now carries one non-empty `bio` per round in stable roster
  order, preserves it through `at()` cloning, and rejects missing or empty bios.
- `src/GameScreens.qml` renders wrapped, adaptive-theme biography text on round
  intro (`roundIntroBio`) and round clear (`roundClearBio`).
- `src/GameCanvas.qml` renders a compact identity and biography panel in the
  existing lower status area only after `claimRatio > 0`. The panel is outside
  the Canvas bounds, does not request painting or topology work, replaces the
  control hint after a claim, and yields to the retraction label.
- Added focused exact-copy, cloning, validation, active-round binding,
  first-claim visibility, controller-state preservation, and retraction-priority
  tests. No ending biography content, runtime links, downloads, network calls, or
  profile assets were added.

## TDD and verification

- RED: the initial focused runs failed on missing `bio` data, missing intro/clear
  objects, and the absent play panel.
- GREEN: the final full offscreen suite passed 58 tests with 0 failures and 0
  skips.
- `qmllint` exited 0; output was limited to the pre-existing standalone warnings
  for Omarchy-owned `qs.Ui` and `qs.Commons` imports.
- `omarchy plugin validate .` exited 0.
- `git diff --check` exited 0 with no output.
- The owned-file runtime scan found no `Process`, `Qt.openUrlExternally`,
  `XMLHttpRequest`, or `fetch` use.

## Installed live proof

The distributable was copied to the exact installed path with `rsync -a --delete`
excluding `.git` and `.superpowers`, rescanned, and enabled. A checksum-mode
`rsync -acn --delete` comparison produced no output.

`/tmp/omarch-panic-task10-live-bio.png` is a 1200×750 sRGB capture from a temporary
Wayland QML harness using the installed production `GameController` and
`GameCanvas`. It shows Round 1 at a 16% post-claim reveal with Jason Fried's
identity and exact biography in the lower status area, separated from the board
and HUD. SHA-256:
`366147978f77795a9b80ac529216fdbea3c41f102efa64be1e186c5de9409399`.

Final plugin state is enabled, inactive/hidden, and has no remaining Omarch Panic
window client. No shell restart was needed after the explicit plugin rescan.

## Caveat

The live proof used the existing test-gated controller mode to establish a
deterministic post-claim board without changing installed files or exposing a
production test hook. It exercised the installed renderer on Wayland and exited
immediately after capture.
