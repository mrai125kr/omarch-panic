# Life Resume, Smooth Rendering, and Revealed HUD Design

## Outcome

Omarch Panic must preserve the current round after a non-final life loss, move
continuously at the display refresh cadence, and describe portrait exposure as
`REVEALED` rather than `CLAIM` or `CLAIMED`.

## Life-loss behavior

A non-final hit pauses gameplay for the existing 600 ms `SIGNAL LOST` beat,
then returns directly to `playing`. It must keep the same board and stage
objects, claimed cells, revealed ratio, countdown, enemy/item/effect state, and
round index.

An unfinished cut is not safe progress. On the hit, every active trail cell is
restored to unclaimed territory and the player is rebound to the exact contour
position where that cut began. If the player was already on the contour, the
current contour position is retained. Held input is cleared.

The damaging event is consumed. Hostile projectiles and the current telegraph
are cleared, while enemies and accumulated stage progression remain. When play
resumes, a one-second grace window ignores direct enemy-to-player and
projectile-to-player damage without pausing enemy movement, projectile motion,
expiry, or attack targeting. A newly started active trail remains vulnerable
during grace.

A non-final timeout preserves the same round state but refills the round clock
and resets its warning and speed-pressure state before the 600 ms resume beat.
This prevents an already exhausted clock from consuming the remaining lives.
Ordinary non-final hits continue to preserve the current timer value.

The third life loss still enters `game-over`; explicit retry remains a fresh
round with three lives.

## Smooth rendering

Production timing keeps the deterministic 60 Hz fixed simulation, but obtains
elapsed time from the nanosecond clock instead of the integer-millisecond
clock. This prevents fractional milliseconds from being discarded on every
60.03 Hz display callback.

Both Canvas layers use `Canvas.Threaded`. Qt documents this strategy as
deferring graphics commands to a private rendering thread; the existing
`Canvas.Cooperative` strategy can share the application's render path and does
not guarantee separation from the GUI thread. The player remains a normal Qt
Quick item so its interpolated position can be committed every frame without
waiting for JavaScript canvas painting.

The fixed-step catch-up cap and authoritative collision simulation remain
unchanged.

## HUD copy

The live percentage reads `REVEALED ##%`. Internal engine identifiers such as
`CLAIMED`, `claimRatio`, and claim/flood-fill terminology remain unchanged
because they describe territory state rather than user-facing copy. Result
screens continue to omit a percentage result.

## Acceptance

- A first or second death preserves board identity, stage identity, revealed
  cells and ratio, and enemy state; ordinary hits also preserve timer value.
- An active cut is cancelled to its exact safe contour origin before resume.
- After 600 ms the controller enters `playing`, not `round-intro`, with one
  second of direct-contact grace while hazards continue simulating and active
  trails remain vulnerable.
- A non-final timeout refills the round timer and pressure state without
  replacing the board, stage, or revealed progress.
- A third death still enters `game-over`.
- Production elapsed time uses sub-millisecond precision.
- Static and dynamic canvases request private threaded rendering.
- The only live percentage label is `REVEALED ##%`.
- Focused controller, board, canvas, and campaign tests pass, followed by the
  complete automated suite and fresh-shell live 60 fps adversarial QA.
