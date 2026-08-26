import QtQuick
import QtTest
import "../src"
import "../src/BoardEngine.js" as BoardEngine

TestCase {
  name: "GameController"
  when: windowShown

  Component { id: subject; GameController { autoTick: false } }

  function makeGame() {
    return createTemporaryObject(subject, this)
  }

  function advanceFrames(game, milliseconds) {
    let remaining = milliseconds
    while (remaining > 0) {
      const slice = Math.min(16, remaining)
      game.advance(slice)
      remaining -= slice
    }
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
  }

  function test_round_intro_transitions_after_one_point_five_seconds() {
    const game = makeGame()
    game.startCampaign()
    advanceFrames(game, 1499)
    compare(game.state, "round-intro")
    advanceFrames(game, 17)
    compare(game.state, "playing")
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
    game.primaryEnemies = []
    game.sparks = []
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
    game.primaryEnemies = []
    game.sparks = []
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

  function test_delayed_scheduled_tick_consumes_full_delta_once_with_physics_cap() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.primaryEnemies = []
    game.sparks = []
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
    fuzzyCompare(game.secondsRemaining, 179, 0.001)
    verify(game._accumulatedMilliseconds < game.fixedStepMilliseconds)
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

  function test_pressure_never_exceeds_engine_cap() {
    const game = makeGame()
    game.startRound(9); game.beginPlayForTest()
    game.primaryEnemies = []
    game.sparks = []
    game.advance(179000)
    verify(game.speedMultiplier <= 1.35)
    verify(game.speedMultiplier > 1.3)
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
    game.primaryEnemies = []
    game.sparks = []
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
    compare(game.board.player.y, 0)

    game.releaseKey(Qt.Key_Up)
    const closureX = game.board.player.x
    game.pressKey(Qt.Key_Right)
    advanceFrames(game, 40)
    game.releaseKey(Qt.Key_Right)
    verify(game.board.player.x > closureX)
    compare(game.board.mode, "boundary")

    game.pressKey(Qt.Key_Down)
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
    game.sparks = []
    game.pressKey(Qt.Key_Space)
    BoardEngine.stepPlayer(game.board, 1, 0, true)
    game.primaryEnemies = [BoardEngine.createPrimaryEnemy(1, game.board.player.y, 1, 0, 0)]

    game.advance(17)
    compare(game.state, "life-lost")
    compare(game.lives, 2)
    game.advance(100)
    compare(game.lives, 2)
  }

  function test_primary_touching_player_loses_exactly_one_life() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.sparks = []
    game.primaryEnemies = [BoardEngine.createPrimaryEnemy(game.board.player.x,
      game.board.player.y, 1, 0, 0)]
    game.advance(17)
    compare(game.state, "life-lost")
    compare(game.lives, 2)
    game.advance(100)
    compare(game.lives, 2)
  }

  function test_spark_touching_player_loses_exactly_one_life() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    game.primaryEnemies = []
    game.board.boundaryPaths = [[{ x: game.board.player.x, y: game.board.player.y }]]
    game.sparks = [BoardEngine.createSpark(0, 1, 0)]
    game.advance(17)
    compare(game.state, "life-lost")
    compare(game.lives, 2)
    game.advance(100)
    compare(game.lives, 2)
  }
}
