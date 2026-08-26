import QtQuick
import QtTest
import "../src"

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
    compare(game.secondsRemaining, 90)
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
    game.pressKey(Qt.Key_Space)
    advanceFrames(game, 1100)
    verify(game.secondsRemaining < 90)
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
    advanceFrames(game, 45050)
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

    game.advance(64000)

    fuzzyCompare(game.secondsRemaining, 1, 0.001)
    verify(game.hudWarning)
    compare(warningSpy.count, 10)
    for (let index = 0; index < warningSpy.count; index++)
      compare(warningSpy.signalArguments[index][0], "warning")
  }

  function test_most_recent_direction_has_priority() {
    const game = makeGame()
    game.startCampaign(); game.beginPlayForTest()
    const startY = game.board.player.y
    game.pressKey(Qt.Key_Up)
    game.pressKey(Qt.Key_Down)
    advanceFrames(game, 200)
    verify(game.board.player.y > startY)
    game.releaseKey(Qt.Key_Down)
    advanceFrames(game, 200)
    verify(game.board.player.y <= startY)
  }

  function test_pressure_never_exceeds_engine_cap() {
    const game = makeGame()
    game.startRound(9); game.beginPlayForTest()
    advanceFrames(game, 64000)
    verify(game.speedMultiplier <= 1.35)
    verify(game.speedMultiplier > 1.3)
  }
}
