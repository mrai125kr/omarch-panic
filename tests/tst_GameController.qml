import QtQuick
import QtTest
import "../src"
import "../src/BoardEngine.js" as BoardEngine

TestCase {
  name: "GameController"
  when: windowShown

  Component { id: subject; GameController { autoTick: false } }
  Component { id: productionSubject; GameController { autoTick: true } }

  function makeGame() {
    return createTemporaryObject(subject, this)
  }

  function makeProductionGame() {
    return createTemporaryObject(productionSubject, this)
  }

  function test_production_driver_exposes_frame_animation_timing() {
    const game = makeProductionGame()

    verify(typeof game.tickTimer.frameTime === "number")
    compare(typeof game.tickTimer.interval, "undefined")
  }

  function test_production_driver_runs_only_for_live_states() {
    const game = makeProductionGame()
    game.showTitle()
    verify(!game.tickTimer.running)

    game.startCampaign()
    verify(game.tickTimer.running)
    game.beginPlaying()
    verify(game.tickTimer.running)
    game.pause()
    verify(!game.tickTimer.running)
    game.resume()
    verify(game.tickTimer.running)
    game._loseLife(true)
    compare(game.state, "life-lost")
    verify(game.tickTimer.running)
  }

  function statefulClock() {
    return Qt.createQmlObject(`
      import QtQuick
      QtObject {
        property real now: 0
        property real baseline: 0
        function restartMs() {
          const delta = now - baseline
          baseline = now
          return delta
        }
      }
    `, this)
  }

  function advanceFrames(game, milliseconds) {
    let remaining = milliseconds
    while (remaining > 0) {
      const slice = Math.min(16, remaining)
      game.advance(slice)
      remaining -= slice
    }
  }

  function clearHazards(game) {
    game.stage.boss = null
    game.stage.minors = []
    game.stage.projectiles = []
  }

  function contourIsConcave(board) {
    for (let cycleIndex = 0; cycleIndex < board.contour.cycles.length; cycleIndex++) {
      const cycle = board.contour.cycles[cycleIndex]
      let leftTurns = 0
      let rightTurns = 0
      for (let index = 0; index < cycle.length; index++) {
        const first = board.contour.segments[cycle[index]]
        const second = board.contour.segments[cycle[(index + 1) % cycle.length]]
        const cross = first.dx * second.dy - first.dy * second.dx
        if (cross > 0) leftTurns++
        else if (cross < 0) rightTurns++
      }
      if (leftTurns > 0 && rightTurns > 0) return true
    }
    return false
  }

  function keyForDirection(dx, dy) {
    if (dx < 0) return Qt.Key_Left
    if (dx > 0) return Qt.Key_Right
    if (dy < 0) return Qt.Key_Up
    return Qt.Key_Down
  }

  function test_campaign_starts_with_three_lives() {
    const game = makeGame()
    game.startCampaign()
    compare(game.roundIndex, 0)
    compare(game.lives, 3)
    compare(game.state, "round-intro")
    compare(game.secondsRemaining, 180)
    compare(game.playerSpeed, 30)
    compare(game.roundClearTarget, 0.80)
    verify(game.stage !== null)
    verify(game.boss === game.stage.boss)
    verify(game.minorEnemies === game.stage.minors)
    verify(game.projectiles === game.stage.projectiles)
    compare(game.fieldItem, null)
  }

  function test_round_intro_transitions_after_one_point_five_seconds() {
    const game = makeGame()
    game.startCampaign()
    advanceFrames(game, 1499)
    compare(game.state, "round-intro")
    advanceFrames(game, 17)
    compare(game.state, "playing")
  }

  function test_production_ticks_advance_round_intro_without_charging_round_clock() {
    const game = makeGame()
    const fakeClock = statefulClock()
    game.elapsedClock = fakeClock
    game.startCampaign()

    fakeClock.now = 1500
    game._productionTick()

    compare(game.state, "playing")
    fuzzyCompare(game.secondsRemaining, 180, 0.001)
  }

  function test_production_ticks_resume_lost_life_on_same_round() {
    const game = makeGame()
    const fakeClock = statefulClock()
    game.elapsedClock = fakeClock
    game.startCampaign()
    game.beginPlaying()
    const lostRoundBoard = game.board
    game.loseLifeForTest()

    fakeClock.now = 600
    game._productionTick()

    compare(game.state, "playing")
    verify(game.board === lostRoundBoard)
    fuzzyCompare(game.secondsRemaining, 180, 0.001)
  }

  function test_non_final_death_preserves_round_progress_and_consumes_immediate_attack() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.stage.boss.speed = 0
    game.stage.minors[0].speed = 0
    const board = game.board
    const stage = game.stage
    const boss = stage.boss
    const minor = stage.minors[0]
    const bossPosition = { x: boss.x, y: boss.y }
    const minorPosition = { x: minor.x, y: minor.y }
    game.claimRatio = 0.27
    game.advance(1000)
    const secondsRemaining = game.secondsRemaining
    const elapsed = game._roundElapsedMilliseconds
    const origin = BoardEngine.playerPosition(board)
    BoardEngine.advancePlayer(board, 1, 0, 2, true)
    verify(board.trail.length > 0)
    BoardEngine.setCellForTest(board, 6, 6, BoardEngine.CLAIMED)
    stage.projectiles.push({ kind: "projectile", x: 10, y: 6,
      vx: 1, vy: 0, speed: 0, ttlMs: 1000, turnRate: 0 })
    compare(game.projectiles.length, 1)
    stage.telegraphTarget = { x: 4, y: 5 }
    stage.telegraphKind = "cross"
    stage.attackElapsedMs = stage.attackIntervalMs - 100

    game.loseLifeForTest()

    compare(game.state, "life-lost")
    compare(game.lives, 2)
    verify(game.board === board)
    verify(game.stage === stage)
    verify(stage.boss === boss)
    verify(stage.minors[0] === minor)
    fuzzyCompare(boss.x, bossPosition.x, 0.000001)
    fuzzyCompare(boss.y, bossPosition.y, 0.000001)
    fuzzyCompare(minor.x, minorPosition.x, 0.000001)
    fuzzyCompare(minor.y, minorPosition.y, 0.000001)
    fuzzyCompare(game.claimRatio, 0.27, 0.000001)
    fuzzyCompare(game.secondsRemaining, secondsRemaining, 0.000001)
    fuzzyCompare(game._roundElapsedMilliseconds, elapsed, 0.000001)
    compare(BoardEngine.cellAt(board, 6, 6), BoardEngine.CLAIMED)
    compare(board.mode, "boundary")
    compare(board.trail.length, 0)
    fuzzyCompare(BoardEngine.playerPosition(board).x, origin.x, 0.000001)
    fuzzyCompare(BoardEngine.playerPosition(board).y, origin.y, 0.000001)
    compare(stage.projectiles.length, 0)
    verify(game.projectiles === stage.projectiles)
    compare(game.projectiles.length, 0)
    compare(stage.telegraphTarget, null)
    compare(stage.telegraphKind, "")
    compare(stage.attackElapsedMs, 0)

    game.advance(599)
    compare(game.state, "life-lost")
    game.advance(1)
    compare(game.state, "playing")
    verify(game.board === board)
    verify(game.stage === stage)
    verify(stage.boss === boss)
    verify(stage.minors[0] === minor)
    fuzzyCompare(boss.x, bossPosition.x, 0.000001)
    fuzzyCompare(boss.y, bossPosition.y, 0.000001)
    fuzzyCompare(minor.x, minorPosition.x, 0.000001)
    fuzzyCompare(minor.y, minorPosition.y, 0.000001)
    fuzzyCompare(game.claimRatio, 0.27, 0.000001)
    fuzzyCompare(game.secondsRemaining, secondsRemaining, 0.000001)
    fuzzyCompare(game._roundElapsedMilliseconds, elapsed, 0.000001)
  }

  function test_moving_boss_escapes_during_grace_without_hit_at_expiry() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.loseLifeForTest()
    game.advance(600)
    compare(game.state, "playing")
    compare(game.lives, 2)
    game.stage.minors = []
    game.stage.projectiles = []
    const player = BoardEngine.playerPosition(game.board)
    game.stage.boss.x = player.x + 0.49
    game.stage.boss.y = player.y
    game.stage.boss.vx = 1
    game.stage.boss.vy = 0
    game.stage.boss.speed = 2
    game.stage.boss.redirectMs = 100000
    const initialBossX = game.stage.boss.x

    game._fixedStep(999)
    compare(game.state, "playing")
    compare(game.lives, 2)
    verify(game.stage.boss.x > initialBossX + 1)
    game._fixedStep(1)
    compare(game.state, "playing")
    compare(game.lives, 2)
    game._fixedStep(1)
    compare(game.state, "playing")
    compare(game.lives, 2)
  }

  function test_active_trail_contact_still_damages_during_grace() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.loseLifeForTest()
    game.advance(600)
    game.stage.minors = []
    game.stage.projectiles = []
    BoardEngine.advancePlayer(game.board, 1, 0, 0.25, true)
    const connector = game.board.connector.start
    game.stage.boss.x = (connector.from.x + connector.to.x) * 0.5
    game.stage.boss.y = (connector.from.y + connector.to.y) * 0.5
    game.stage.boss.speed = 0

    game._fixedStep(1)

    compare(game.state, "life-lost")
    compare(game.lives, 1)
  }

  function test_focus_pause_clears_input() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.pressKey(Qt.Key_Right); game.pressKey(Qt.Key_Space)
    game.pause()
    compare(game.state, "paused")
    compare(Object.keys(game.heldDirections).length, 0)
    verify(!game.spaceHeld)
  }

  function test_monitor_change_pauses_and_clears_input_once() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.monitorIdentity = "DP-1"
    game.pressKey(Qt.Key_Right); game.pressKey(Qt.Key_Space)
    verify(game.handleMonitorChange("DP-2"))
    compare(game.state, "paused")
    compare(Object.keys(game.heldDirections).length, 0)
    verify(!game.spaceHeld)
    verify(!game.handleMonitorChange("DP-2"))
    compare(game.monitorIdentity, "DP-2")
  }

  function test_third_hit_enters_game_over_and_retry_keeps_round() {
    const game = makeGame()
    game.startRound(4); game.beginPlayForTest()
    game.loseLifeForTest(); game.loseLifeForTest(); game.loseLifeForTest()
    compare(game.state, "game-over")
    game.retryRound()
    compare(game.roundIndex, 4)
    compare(game.lives, 3)
    compare(game.state, "round-intro")
  }

  function test_round_ten_clear_enters_ending() {
    const game = makeGame()
    game.startRound(9); game.beginPlayForTest(); game.clearRoundForTest()
    compare(game.state, "ending")
  }

  function test_earlier_round_clear_waits_for_space() {
    const game = makeGame()
    game.startRound(2); game.beginPlayForTest(); game.clearRoundForTest()
    compare(game.state, "round-clear")
    game.pressKey(Qt.Key_Right)
    compare(game.state, "round-clear")
    game.pressKey(Qt.Key_Space)
    compare(game.roundIndex, 3)
    compare(game.state, "round-intro")
  }

  function test_timer_runs_while_drawing_and_retracting() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    clearHazards(game)
    game.pressKey(Qt.Key_Space)
    advanceFrames(game, 1100)
    verify(game.secondsRemaining < 180)
    game.releaseKey(Qt.Key_Space)
    const afterDrawing = game.secondsRemaining
    advanceFrames(game, 1100)
    verify(game.secondsRemaining < afterDrawing)
  }

  function test_warning_state_and_final_ticks() {
    const game = makeGame()
    const warningSpy = Qt.createQmlObject(
      'import QtTest; SignalSpy { signalName: "soundRequested" }', this)
    warningSpy.target = game
    game.startRound(9); game.beginPlayForTest()
    clearHazards(game)
    game.advance(160050)
    verify(game.hudWarning)
    verify(game.secondsRemaining <= 20)
    advanceFrames(game, 9000)
    verify(game.secondsRemaining <= 11)
    const beforeTicks = warningSpy.count
    advanceFrames(game, 10000)
    compare(warningSpy.count - beforeTicks, 10)
    for (let index = beforeTicks; index < warningSpy.count; index++)
      compare(warningSpy.signalArguments[index][0], "warning")
  }

  function test_large_advance_keeps_wall_clock_countdown_and_warning_ticks() {
    const game = makeGame()
    const warningSpy = Qt.createQmlObject(
      'import QtTest; SignalSpy { signalName: "soundRequested" }', this)
    warningSpy.target = game
    game.startRound(9); game.beginPlayForTest()

    game.advance(179000)

    fuzzyCompare(game.secondsRemaining, 1, 0.001)
    verify(game.hudWarning)
    compare(warningSpy.count, 10)
    for (let index = 0; index < warningSpy.count; index++)
      compare(warningSpy.signalArguments[index][0], "warning")
  }

  function test_delayed_scheduled_tick_preserves_player_distance_and_time() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    clearHazards(game)
    const start = BoardEngine.playerPosition(game.board)
    game.pressKey(Qt.Key_Up)
    const fakeClock = Qt.createQmlObject(`
      import QtQuick
      QtObject {
        property var deltas: [1000, 0]
        function restartMs() { return deltas.shift() }
      }
    `, this)
    game.elapsedClock = fakeClock
    game._productionTick()
    game._productionTick()
    const position = BoardEngine.playerPosition(game.board)
    fuzzyCompare(game.secondsRemaining, 179, 0.001)
    fuzzyCompare(start.y - position.y, 30, 0.001)
    verify(game._accumulatedMilliseconds < game.fixedStepMilliseconds)
  }

  function test_jittered_callbacks_match_smooth_movement_for_same_elapsed_time() {
    const smooth = makeGame()
    const jittered = makeGame()
    smooth.startCampaign(); smooth.beginPlayForTest(); clearHazards(smooth)
    jittered.startCampaign(); jittered.beginPlayForTest(); clearHazards(jittered)
    smooth.pressKey(Qt.Key_Up)
    jittered.pressKey(Qt.Key_Up)

    advanceFrames(smooth, 1000)
    const delays = [7, 49, 3, 120, 16, 80, 225, 500]
    for (let index = 0; index < delays.length; index++)
      jittered.advance(delays[index])

    const smoothPosition = BoardEngine.playerPosition(smooth.board)
    const jitteredPosition = BoardEngine.playerPosition(jittered.board)
    fuzzyCompare(jitteredPosition.x, smoothPosition.x, 0.000001)
    fuzzyCompare(jitteredPosition.y, smoothPosition.y, 0.000001)
    fuzzyCompare(jittered.secondsRemaining, smooth.secondsRemaining, 0.000001)
  }

  function test_production_tick_prefers_nanosecond_elapsed_clock() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    clearHazards(game)
    const fakeClock = Qt.createQmlObject(`
      import QtQuick
      QtObject {
        property int nsCalls: 0
        property int msCalls: 0
        function restartNs() { nsCalls++; return 1000000000 }
        function restartMs() { msCalls++; return 9000 }
      }
    `, this)
    game.elapsedClock = fakeClock

    game._productionTick()

    compare(fakeClock.nsCalls, 1)
    compare(fakeClock.msCalls, 0)
    fuzzyCompare(game.secondsRemaining, 179, 0.001)
  }

  function test_hidden_reopen_discards_inactive_clock_baseline() {
    const game = makeGame()
    const fakeClock = statefulClock()
    game.elapsedClock = fakeClock
    fakeClock.now = 96000

    game.showTitle()
    game.startCampaign()
    game.beginPlaying()
    fakeClock.now += 6000
    game._productionTick()

    fuzzyCompare(game.secondsRemaining, 174, 0.001)
  }

  function test_pause_resume_credits_only_active_play_time() {
    const game = makeGame()
    const fakeClock = statefulClock()
    game.elapsedClock = fakeClock
    game.startCampaign()
    game.beginPlaying()

    fakeClock.now += 1000
    game.pause()
    compare(game.state, "paused")
    fuzzyCompare(game.secondsRemaining, 179, 0.001)

    fakeClock.now += 96000
    game.resume()
    fakeClock.now += 1000
    game._productionTick()

    fuzzyCompare(game.secondsRemaining, 178, 0.001)
  }

  function test_pause_does_not_overwrite_state_from_credited_timeout() {
    const game = makeGame()
    const fakeClock = statefulClock()
    game.elapsedClock = fakeClock
    game.startCampaign()
    game.beginPlaying()

    fakeClock.now = 180000
    game.pause()

    compare(game.state, "life-lost")
    compare(game.lives, 2)
    fuzzyCompare(game.secondsRemaining, 180, 0.001)
  }

  function test_non_final_timeout_refills_clock_without_chaining_lives() {
    const game = makeGame()
    game.startCampaign(); game.beginPlaying(); clearHazards(game)
    const board = game.board
    const stage = game.stage
    game.claimRatio = 0.31
    game.hudWarning = true
    game.speedMultiplier = 1.35

    game.advance(180000)

    compare(game.state, "life-lost")
    compare(game.lives, 2)
    verify(game.board === board)
    verify(game.stage === stage)
    fuzzyCompare(game.claimRatio, 0.31, 0.000001)
    fuzzyCompare(game.secondsRemaining, 180, 0.001)
    fuzzyCompare(game._roundElapsedMilliseconds, 0, 0.001)
    verify(!game.hudWarning)
    fuzzyCompare(game.speedMultiplier, 1, 0.001)

    game.advance(600)
    game.advance(5000)

    compare(game.state, "playing")
    compare(game.lives, 2)
    fuzzyCompare(game.secondsRemaining, 175, 0.001)
  }

  function test_third_timeout_still_enters_game_over() {
    const game = makeGame()
    game.startCampaign(); game.beginPlaying(); clearHazards(game)

    game.advance(180000)
    game.advance(600)
    game.advance(180000)
    game.advance(600)
    game.advance(180000)

    compare(game.state, "game-over")
    compare(game.lives, 0)
  }

  function test_most_recent_direction_has_priority() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    const startY = game.board.player.y
    game.pressKey(Qt.Key_Up)
    game.pressKey(Qt.Key_Down)
    advanceFrames(game, 200)
    const afterDown = BoardEngine.playerPosition(game.board).y
    verify(afterDown > startY)
    game.releaseKey(Qt.Key_Down)
    advanceFrames(game, 200)
    verify(BoardEngine.playerPosition(game.board).y < afterDown)
  }

  function test_blocked_recent_direction_keeps_moving_on_older_held_direction() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest(); clearHazards(game)
    game.pressKey(Qt.Key_Up)
    advanceFrames(game, 160)
    const beforeBufferedTurn = BoardEngine.playerPosition(game.board)

    game.pressKey(Qt.Key_Right)
    advanceFrames(game, 160)

    const afterBufferedTurn = BoardEngine.playerPosition(game.board)
    fuzzyCompare(afterBufferedTurn.x, beforeBufferedTurn.x, 0.001)
    verify(afterBufferedTurn.y < beforeBufferedTurn.y - 4,
      "an early turn input must not stall legal movement toward the corner")
  }

  function test_quick_turn_tap_is_buffered_until_the_next_grid_center() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest(); clearHazards(game)
    game.pressKey(Qt.Key_Space)
    game.pressKey(Qt.Key_Right)
    game.advance(34)
    fuzzyCompare(BoardEngine.playerPosition(game.board).y, 34.5, 0.001)

    game.pressKey(Qt.Key_Up)
    game.releaseKey(Qt.Key_Up)
    game.advance(100)

    const position = BoardEngine.playerPosition(game.board)
    fuzzyCompare(position.y, 33.5, 0.001)
  }

  function test_boundary_turn_tap_survives_a_human_preturn_window() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest(); clearHazards(game)
    game.pressKey(Qt.Key_Up)
    advanceFrames(game, 960)
    const beforeTap = BoardEngine.playerPosition(game.board)
    verify(beforeTap.y > 5 && beforeTap.y < 7)

    game.pressKey(Qt.Key_Right)
    game.releaseKey(Qt.Key_Right)
    advanceFrames(game, 250)

    const afterTurn = BoardEngine.playerPosition(game.board)
    fuzzyCompare(afterTurn.y, 1, 0.001)
    verify(afterTurn.x > 1.01,
      "the queued turn must survive until the outer corner")
  }

  function test_unconsumed_turn_tap_expires_without_ghost_movement() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest(); clearHazards(game)
    const origin = BoardEngine.playerPosition(game.board)
    game.pressKey(Qt.Key_Right)
    game.releaseKey(Qt.Key_Right)

    advanceFrames(game, 200)
    game.pressKey(Qt.Key_Space)
    advanceFrames(game, 34)

    compare(game.board.mode, "boundary")
    fuzzyCompare(BoardEngine.playerPosition(game.board).x, origin.x, 0.001)
    fuzzyCompare(BoardEngine.playerPosition(game.board).y, origin.y, 0.001)
  }

  function test_delayed_callback_keeps_buffered_turn_until_corner_is_reached() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest(); clearHazards(game)
    game.pressKey(Qt.Key_Up)
    advanceFrames(game, 1000)

    game.pressKey(Qt.Key_Right)
    game.releaseKey(Qt.Key_Right)
    game.advance(200)

    const position = BoardEngine.playerPosition(game.board)

    compare(game.board.mode, "boundary")
    fuzzyCompare(position.y, 1, 0.001)
    verify(position.x > 1.4,
      "the queued turn must be consumed before simulated-time expiry")
  }

  function test_pause_discards_buffered_tap_without_ghost_movement() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest(); clearHazards(game)
    const origin = BoardEngine.playerPosition(game.board)
    game.pressKey(Qt.Key_Right)
    game.releaseKey(Qt.Key_Right)

    game.pause()
    game.resume()
    game.pressKey(Qt.Key_Space)
    advanceFrames(game, 34)

    compare(game.board.mode, "boundary")
    fuzzyCompare(BoardEngine.playerPosition(game.board).x, origin.x, 0.001)
    fuzzyCompare(BoardEngine.playerPosition(game.board).y, origin.y, 0.001)
  }

  function test_arrow_auto_repeat_does_not_steal_recent_physical_direction() {
    const game = makeGame()
    game.startCampaign(); game.beginPlaying()
    game.pressKey(Qt.Key_Right, false)
    game.pressKey(Qt.Key_Up, false)
    game.pressKey(Qt.Key_Right, true)
    compare(game._activeDirection().x, 0)
    compare(game._activeDirection().y, -1)
  }

  function test_arrow_auto_repeat_release_does_not_clear_held_direction() {
    const game = makeGame()
    game.startCampaign(); game.beginPlaying()
    game.pressKey(Qt.Key_Right, false)
    game.releaseKey(Qt.Key_Right, true)
    compare(game._activeDirection().x, 1)
    compare(game._activeDirection().y, 0)
  }

  function test_presentation_moves_on_each_sixteen_millisecond_callback() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest(); clearHazards(game)
    const frameSpy = Qt.createQmlObject(
      'import QtTest; SignalSpy { signalName: "frameChanged" }', this)
    frameSpy.target = game
    game.pressKey(Qt.Key_Up)
    const authoritativeStart = BoardEngine.playerPosition(game.board).y
    const positions = []

    for (let frame = 0; frame < 60; frame++) {
      game.advance(16)
      positions.push(game.presentationPosition.y)
    }

    fuzzyCompare(BoardEngine.playerPosition(game.board).y,
      authoritativeStart - 28.5, 0.001)
    fuzzyCompare(positions[0], authoritativeStart, 0.001)
    compare(frameSpy.count, 60)
    for (let frame = 2; frame < positions.length; frame++)
      verify(positions[frame] < positions[frame - 1] - 0.001,
        "presentation plateau at callback " + frame)
  }

  function test_presentation_history_snaps_to_restored_origin_after_life_resume() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest(); clearHazards(game)
    const origin = BoardEngine.playerPosition(game.board)
    BoardEngine.advancePlayer(game.board, 1, 0, 4, true)
    game._snapPresentation()
    verify(game.board.trail.length > 0)
    const board = game.board

    game.loseLifeForTest()
    game.advance(600)

    compare(game.state, "playing")
    verify(game.board === board)
    fuzzyCompare(game.presentationPosition.x, origin.x, 0.0001)
    fuzzyCompare(game.presentationPosition.y, origin.y, 0.0001)
    fuzzyCompare(game._presentationPreviousPosition.y, origin.y, 0.0001)
    fuzzyCompare(game._presentationCurrentPosition.y, origin.y, 0.0001)
  }

  function test_fixed_step_does_not_recalculate_claim_ratio_without_closure() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest(); clearHazards(game)
    BoardEngine.setCellForTest(game.board, 1, 1, 1)

    game.advance(17)

    compare(game.claimRatio, 0)
  }

  function test_pressure_never_exceeds_engine_cap() {
    const game = makeGame()
    game.startRound(9); game.beginPlayForTest()
    clearHazards(game)
    game.advance(179000)
    verify(game.speedMultiplier <= 1.35)
    verify(game.speedMultiplier > 1.3)
  }

  function test_round_pressure_multiplier_accelerates_actual_boss_motion() {
    const game = makeGame()
    game.startRound(9); game.beginPlayForTest()
    clearHazards(game)
    game.advance(178000)
    game.stage.boss = {
      kind: "boss", x: 60, y: 20, vx: 1, vy: 0,
      speed: 9.7, redirectMs: 1000000, seed: 1
    }
    game.stage.pursuitStrength = 0
    game.stage.attackIntervalMs = 1000000
    game.stage.itemIntervalMs = 1000000
    const before = game.stage.boss.x

    game.advance(20)

    const expected = 9.7 * game.fixedStepMilliseconds / 1000
      * game.speedMultiplier
    fuzzyCompare(game.stage.boss.x - before, expected, 0.000001)
  }

  function test_retry_uses_a_fresh_enemy_motion_seed() {
    const game = makeGame()
    game.startCampaign()
    const firstSeed = game.stage.boss.seed

    game.retryRound()

    verify(game.stage.boss.seed !== firstSeed)
  }

  function test_round_clear_threshold_is_eighty_percent() {
    const game = makeGame()
    compare(game.roundClearTarget, 0.80)
    verify(!game._isRoundClear(0.7999))
    verify(game._isRoundClear(0.80))
  }

  function test_held_space_continues_through_closure_boundary_travel_and_second_cut() {
    const game = makeGame()
    const spaceSpy = Qt.createQmlObject(
      'import QtTest; SignalSpy { signalName: "spaceHeldChanged" }', this)
    spaceSpy.target = game
    game.startCampaign(); game.beginPlayForTest()
    clearHazards(game)
    game.pressKey(Qt.Key_Space)
    compare(spaceSpy.count, 1)
    game.pressKey(Qt.Key_Right)
    advanceFrames(game, 40)
    game.releaseKey(Qt.Key_Right)
    game.pressKey(Qt.Key_Up)
    advanceFrames(game, 1200)

    compare(game.state, "playing")
    verify(game.spaceHeld)
    compare(spaceSpy.count, 1)
    compare(game.board.mode, "boundary")
    compare(game.board.trail.length, 0)
    verify(BoardEngine.pointIsOnContour(game.board,
      BoardEngine.playerPosition(game.board)))
    verify(contourIsConcave(game.board))

    game.releaseKey(Qt.Key_Up)
    const closurePosition = BoardEngine.playerPosition(game.board)
    let segment = game.board.contour.segments[game.board.boundary.segmentIndex]
    const boundaryKey = keyForDirection(segment.dx, segment.dy)
    game.pressKey(boundaryKey)
    advanceFrames(game, 40)
    game.releaseKey(boundaryKey)
    const movedPosition = BoardEngine.playerPosition(game.board)
    verify(Math.abs(movedPosition.x - closurePosition.x)
      + Math.abs(movedPosition.y - closurePosition.y) > 0.5)
    compare(game.board.mode, "boundary")

    segment = game.board.contour.segments[game.board.boundary.segmentIndex]
    const inwardKey = keyForDirection(segment.unclaimedX - segment.claimedX,
      segment.unclaimedY - segment.claimedY)
    game.pressKey(inwardKey)
    advanceFrames(game, 40)
    verify(game.spaceHeld)
    compare(spaceSpy.count, 1)
    compare(game.board.mode, "drawing")
    verify(game.board.trail.length > 0)
  }

  function test_control_hint_lifecycle() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    verify(game.showControlHint)

    game.pressKey(Qt.Key_Up)
    advanceFrames(game, 50)
    verify(!game.showControlHint)
    game.releaseKey(Qt.Key_Up)

    game.startRound(1); game.beginPlayForTest()
    verify(!game.showControlHint)
    advanceFrames(game, 4990)
    verify(!game.showControlHint)
    advanceFrames(game, 20)
    verify(game.showControlHint)

    game.pressKey(Qt.Key_Down)
    advanceFrames(game, 50)
    verify(!game.showControlHint)
  }

  function test_enemy_touching_active_trail_loses_exactly_one_life() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.pressKey(Qt.Key_Space)
    BoardEngine.stepPlayer(game.board, 1, 0, true)
    game.stage.minors = []
    game.stage.projectiles = []
    game.stage.boss.x = 1
    game.stage.boss.y = game.board.player.y
    game.stage.boss.speed = 0

    game.advance(17)
    compare(game.state, "life-lost")
    compare(game.lives, 2)
    game.advance(100)
    compare(game.lives, 2)
  }

  function test_boss_touching_player_loses_exactly_one_life() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.stage.minors = []
    game.stage.projectiles = []
    game.stage.boss.x = game.board.player.x
    game.stage.boss.y = game.board.player.y
    game.stage.boss.speed = 0
    game.advance(17)
    compare(game.state, "life-lost")
    compare(game.lives, 2)
    game.advance(100)
    compare(game.lives, 2)
  }

  function test_projectile_touching_player_loses_exactly_one_life() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.stage.boss = null
    game.stage.minors = []
    game.stage.projectiles = [{ kind: "projectile", x: game.board.player.x,
      y: game.board.player.y, vx: 1, vy: 0, speed: 0, ttlMs: 1000, turnRate: 0 }]
    game.advance(17)
    compare(game.state, "life-lost")
    compare(game.lives, 2)
    game.advance(100)
    compare(game.lives, 2)
  }

  function test_time_item_adds_ten_seconds_with_190_second_cap() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest(); clearHazards(game)
    game.advance(20000)
    fuzzyCompare(game.secondsRemaining, 160, 0.001)
    game._applyItemEffect("time")
    fuzzyCompare(game.secondsRemaining, 170, 0.001)
    game._applyItemEffect("time")
    game._applyItemEffect("time")
    fuzzyCompare(game.secondsRemaining, 190, 0.001)
    advanceFrames(game, 1000)
    fuzzyCompare(game.secondsRemaining, 189, 0.05)
  }

  function test_boss_attack_requests_attack_audio() {
    const game = makeGame()
    const soundSpy = Qt.createQmlObject(
      'import QtTest; SignalSpy { signalName: "soundRequested" }', this)
    soundSpy.target = game
    game.startCampaign(); game.beginPlayForTest()
    game.stage.minors = []
    game.stage.projectiles = []
    game.stage.boss.x = 60
    game.stage.boss.y = 34
    game.stage.boss.speed = 0
    game.stage.attackElapsedMs = game.stage.attackIntervalMs

    game.advance(17)

    compare(soundSpy.count, 1)
    compare(soundSpy.signalArguments[0][0], "attack")
  }

  function test_telegraph_requests_attack_audio_before_projectile_launch() {
    const game = makeGame()
    const soundSpy = Qt.createQmlObject(
      'import QtTest; SignalSpy { signalName: "soundRequested" }', this)
    soundSpy.target = game
    game.startRound(7); game.beginPlayForTest()
    game.stage.minors = []
    game.stage.projectiles = []
    game.stage.boss.speed = 0
    game.stage.attackElapsedMs = game.stage.attackIntervalMs - 650

    game.advance(17)

    compare(game.projectiles.length, 0)
    verify(game.telegraphTarget !== null)
    compare(game.telegraphKind, "cross")
    compare(soundSpy.count, 1)
    compare(soundSpy.signalArguments[0][0], "attack")
  }

  function test_captured_item_effect_requests_item_audio() {
    const game = makeGame()
    const soundSpy = Qt.createQmlObject(
      'import QtTest; SignalSpy { signalName: "soundRequested" }', this)
    soundSpy.target = game
    game.startCampaign(); game.beginPlayForTest(); clearHazards(game)

    game._applyItemEffect("time")

    compare(soundSpy.count, 1)
    compare(soundSpy.signalArguments[0][0], "item")
  }

  function test_enemy_freeze_stops_boss_until_effect_expires() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.stage.minors = []; game.stage.projectiles = []
    game.stage.boss.x = 60; game.stage.boss.y = 34
    game.stage.boss.vx = 1; game.stage.boss.vy = 0; game.stage.boss.redirectMs = 100000
    game.stage.effects.enemyFreezeMs = 50
    const frozenX = game.stage.boss.x
    advanceFrames(game, 34)
    fuzzyCompare(game.stage.boss.x, frozenX, 0.001)
    advanceFrames(game, 40)
    verify(game.stage.boss.x > frozenX)
  }

  function test_enemy_slow_scales_enemy_motion_only() {
    const normal = makeGame(); normal.startCampaign(); normal.beginPlayForTest()
    const slowed = makeGame(); slowed.startCampaign(); slowed.beginPlayForTest()
    const games = [normal, slowed]
    for (let index = 0; index < games.length; index++) {
      const game = games[index]
      game.stage.minors = []; game.stage.projectiles = []
      game.stage.boss.x = 60; game.stage.boss.y = 34
      game.stage.boss.vx = 1; game.stage.boss.vy = 0; game.stage.boss.redirectMs = 100000
      game.pressKey(Qt.Key_Up)
    }
    slowed.stage.effects.enemySlowMs = 1000
    advanceFrames(normal, 34); advanceFrames(slowed, 34)
    const normalEnemyDistance = normal.stage.boss.x - 60
    const slowEnemyDistance = slowed.stage.boss.x - 60
    fuzzyCompare(slowEnemyDistance / normalEnemyDistance, 0.60, 0.02)
    fuzzyCompare(BoardEngine.playerPosition(slowed.board).y,
      BoardEngine.playerPosition(normal.board).y, 0.001)
  }

  function test_player_speed_scales_forward_motion_and_retraction() {
    const normal = makeGame(); normal.startCampaign(); normal.beginPlayForTest(); clearHazards(normal)
    const boosted = makeGame(); boosted.startCampaign(); boosted.beginPlayForTest(); clearHazards(boosted)
    normal.pressKey(Qt.Key_Up); boosted.pressKey(Qt.Key_Up)
    boosted.stage.effects.playerSpeedMs = 1000
    const normalStart = BoardEngine.playerPosition(normal.board).y
    const boostedStart = BoardEngine.playerPosition(boosted.board).y
    normal.advance(17); boosted.advance(17)
    const normalForward = normalStart - BoardEngine.playerPosition(normal.board).y
    const boostedForward = boostedStart - BoardEngine.playerPosition(boosted.board).y
    fuzzyCompare(boostedForward / normalForward, 1.25, 0.02)
    boosted.stage.effects.playerSlowMs = 1000
    fuzzyCompare(boosted._playerEffectMultiplier(), 0.875, 0.001)

    normal.startCampaign(); normal.beginPlayForTest(); clearHazards(normal)
    boosted.startCampaign(); boosted.beginPlayForTest(); clearHazards(boosted)
    const games = [normal, boosted]
    for (let index = 0; index < games.length; index++) {
      const game = games[index]
      game.releaseKey(Qt.Key_Up)
      game.pressKey(Qt.Key_Space)
      BoardEngine.advancePlayer(game.board, 1, 0, 1, true)
      game.releaseKey(Qt.Key_Space)
    }
    boosted.stage.effects.playerSpeedMs = 1000
    const normalRetractionStart = BoardEngine.playerPosition(normal.board)
    const boostedRetractionStart = BoardEngine.playerPosition(boosted.board)
    normal.advance(17); boosted.advance(17)
    const normalPosition = BoardEngine.playerPosition(normal.board)
    const boostedPosition = BoardEngine.playerPosition(boosted.board)
    const normalRetraction = Math.abs(normalPosition.x - normalRetractionStart.x)
      + Math.abs(normalPosition.y - normalRetractionStart.y)
    const boostedRetraction = Math.abs(boostedPosition.x - boostedRetractionStart.x)
      + Math.abs(boostedPosition.y - boostedRetractionStart.y)
    verify(boostedRetraction > normalRetraction)
    fuzzyCompare(boostedRetraction / normalRetraction, 1.25, 0.02)
  }
}
