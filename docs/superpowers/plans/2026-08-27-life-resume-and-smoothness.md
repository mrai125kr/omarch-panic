# Life Resume and Smooth Rendering Implementation Plan

**Goal:** Preserve current-round progress after life loss, eliminate the
observed movement plateaus, and rename the live progress metric to REVEALED.

**Architecture:** BoardEngine owns safe cancellation of unfinished geometry;
GameController owns the life-loss pause, grace period, and high-resolution
clock; GameCanvas owns render strategy and HUD copy.

## Task 1: Safe life resume

**Files:** `src/BoardEngine.js`, `src/GameController.qml`,
`src/GalsPanicEngine.js`, `src/GameScreens.qml`,
`tests/tst_BoardEngine.qml`, `tests/tst_GameController.qml`.

1. Add failing board tests proving active trail cells are cleared and the exact
   saved contour origin is restored, while boundary-mode cancellation is a
   no-op.
2. Add failing controller tests proving a non-final death keeps board/stage
   identity, ratio, timer and enemies, cancels the active cut, clears the
   immediate attack, resumes directly after 600 ms, and prevents damage during
   a one-second direct-contact grace period. Enemy/projectile simulation and
   active-trail damage remain live during grace. A non-final timeout preserves
   round progress but refills the clock and resets warning/speed pressure.
3. Add `BoardEngine.cancelActiveDraw(board)` and the narrow stage hazard reset
   needed to consume the hit.
4. Replace `_createRoundInstance()` in the life-lost transition with same-round
   resume and grace initialization. Update the life-lost copy if needed.
5. Run the BoardEngine and GameController suites.

## Task 2: Frame delivery and HUD copy

**Files:** `src/GameController.qml`, `src/GameCanvas.qml`,
`tests/tst_GameController.qml`, `tests/tst_GameCanvas.qml`,
`tests/tst_Campaign.qml`.

1. Add failing tests for nanosecond production-clock consumption, threaded
   Canvas strategies, and `REVEALED ##%` with no visible `CLAIM` percentage.
2. Read production elapsed time with `restartNs() / 1e6`, retaining a narrow
   fallback for test clocks that expose only `restartMs()`.
3. Change both Canvas layers from Cooperative to Threaded.
4. Change the live HUD copy to `REVEALED` and update copy assertions.
5. Run GameController, GameCanvas, and Campaign suites.

## Task 3: Verification and delivery

1. Run QML lint/plugin validation and the full automated suite.
2. Review the exact diff and request one independent scoped review because the
   life-cycle contract and production rendering path changed together.
3. Synchronize the installed plugin, restart the shell only when naturally
   unlocked, and perform direct adversarial QA: active-cut death/resume,
   preserved claimed territory and timer, grace behavior, long contour motion,
   long held-Space drawing, and REVEALED copy.
4. Capture a 60 fps sample and confirm the prior 3–5-frame movement plateaus do
   not recur during an uninterrupted legal movement segment.
5. Record evidence, integrate the verified branch into main without discarding
   unrelated work, re-synchronize the installed plugin, and prove checksum
   parity.
