import QtQuick
import QtTest
import "../src"

TestCase {
  id: testCase
  name: "Campaign"
  when: windowShown

  property var screenController: null

  Component { id: subject; GameController { autoTick: false } }
  Component { id: productionSubject; GameController { } }
  Component {
    id: screensSubject
    GameScreens {
      width: 1200
      height: 750
      controller: testCase.screenController
    }
  }

  function makeGame() {
    return createTemporaryObject(subject, this)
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

  function containsText(item, pattern) {
    if (item && typeof item.text === "string" && pattern.test(item.text)) return true
    const children = item && item.children ? item.children : []
    for (let index = 0; index < children.length; index++)
      if (containsText(children[index], pattern)) return true
    return false
  }

  function test_all_rounds_reach_ending_in_exact_order() {
    const expectedNames = [
      "Jason Fried", "Patrick Collison", "Drew Houston", "Jack Dorsey",
      "Brendan Iribe", "Matthew Prince", "Michael Dell", "Tobi Lütke",
      "Peter Steinberger", "DHH"
    ]
    const game = makeGame()
    game.startCampaign()

    for (let index = 0; index < expectedNames.length; index++) {
      compare(game.roundIndex, index)
      compare(game.round.name, expectedNames[index])
      game.beginPlayForTest()
      game.clearRoundForTest()
      if (index < expectedNames.length - 1) game.nextRound()
    }

    compare(game.state, "ending")
    compare(game.roundIndex, 9)
    compare(game.round.name, "DHH")
  }

  function test_next_round_advances_once_with_fresh_round_state() {
    const game = makeGame()
    game.startCampaign()
    const firstBoard = game.board
    game.beginPlayForTest()
    game.clearRoundForTest()

    game.nextRound()
    compare(game.roundIndex, 1)
    compare(game.state, "round-intro")
    verify(game.board !== firstBoard)
    compare(game.secondsRemaining, 180)

    const secondBoard = game.board
    game.nextRound()
    compare(game.roundIndex, 1)
    verify(game.board === secondBoard)
    compare(game.secondsRemaining, 180)
  }

  function test_retry_never_changes_patron_and_resets_round() {
    const game = makeGame()
    game.startRound(7)
    const name = game.round.name
    const firstBoard = game.board
    game.beginPlayForTest()
    game.loseLifeForTest()
    game.retryRound()

    compare(game.roundIndex, 7)
    compare(game.round.name, name)
    compare(game.state, "round-intro")
    compare(game.lives, 3)
    compare(game.secondsRemaining, 180)
    verify(game.board !== firstBoard)
  }

  function test_round_ten_clear_never_creates_index_ten() {
    const game = makeGame()
    game.startRound(9)
    const finalBoard = game.board
    game.beginPlayForTest()
    game.clearRoundForTest()

    compare(game.state, "ending")
    compare(game.roundIndex, 9)
    compare(game.round.name, "DHH")
    verify(game.board === finalBoard)
    game.nextRound()
    compare(game.roundIndex, 9)
    compare(game.state, "ending")
  }

  function test_round_intro_biography_binds_to_active_round() {
    const game = makeGame()
    game.startRound(1)
    screenController = game
    const screens = createTemporaryObject(screensSubject, this)
    const biography = findChild(screens, "roundIntroBio")
    verify(biography !== null)
    compare(biography.text,
      "Cofounder and CEO of Stripe, building economic infrastructure for the internet.")
    screens.destroy()
    wait(0)
    screenController = null
  }

  function test_round_intro_space_skip_discards_inactive_clock_baseline() {
    const game = makeGame()
    const fakeClock = statefulClock()
    game.elapsedClock = fakeClock
    game.startCampaign()
    fakeClock.now = 96000
    screenController = game
    const screens = createTemporaryObject(screensSubject, this)

    verify(screens.handlePress(Qt.Key_Space))
    compare(game.state, "playing")
    fakeClock.now += 6000
    game._productionTick()
    fuzzyCompare(game.secondsRemaining, 174, 0.001)

    screens.destroy()
    wait(0)
    screenController = null
  }

  function test_space_activates_selected_pause_menu_option() {
    const game = makeGame()
    game.startCampaign()
    game.beginPlayForTest()
    game.pause()
    compare(game.state, "paused")
    screenController = game
    const screens = createTemporaryObject(screensSubject, this)

    try {
      compare(screens.menuSelection, 0)
      verify(screens.handlePress(Qt.Key_Space))
      compare(game.state, "playing")
    } finally {
      screens.destroy()
      wait(0)
      screenController = null
    }
  }

  function test_round_clear_biography_binds_to_active_round() {
    const game = makeGame()
    game.startRound(2)
    game.beginPlayForTest()
    game.clearRoundForTest()
    screenController = game
    const screens = createTemporaryObject(screensSubject, this)
    const biography = findChild(screens, "roundClearBio")
    verify(biography !== null)
    compare(biography.text,
      "Cofounder and CEO of Dropbox, making files easy to access across computers.")
    screens.destroy()
    wait(0)
    screenController = null
  }

  function test_round_clear_omits_claim_result() {
    const controller = makeGame()
    controller.startCampaign()
    controller.beginPlayForTest()
    controller.clearRoundForTest()
    screenController = controller
    const screens = createTemporaryObject(screensSubject, this)
    verify(!containsText(screens, /^CLAIMED?\s+\d+%$/))
    verify(!containsText(screens, /^REVEALED\s+\d+%$/))
    screens.destroy()
    wait(0)
    screenController = null
  }

  function test_test_hooks_are_disabled_in_production() {
    const game = createTemporaryObject(productionSubject, this)
    verify(!game.testHooksEnabled)
    game.startCampaign()
    const hooks = [game.beginPlayForTest, game.clearRoundForTest, game.loseLifeForTest]
    for (let index = 0; index < hooks.length; index++) {
      let threw = false
      try { hooks[index].call(game) } catch (error) { threw = true }
      verify(threw)
    }
    compare(game.state, "round-intro")
  }

  function test_ending_renders_complete_local_montage_and_exact_copy() {
    const expectedLabels = [
      "FRIED", "COLLISON", "HOUSTON", "DORSEY", "IRIBE",
      "PRINCE", "DELL", "LÜTKE", "STEINBERGER", "DHH"
    ]
    const expectedPortraits = [
      "jason-fried.png", "patrick-collison.png", "drew-houston.png",
      "jack-dorsey.png", "brendan-iribe.png", "matthew-prince.png",
      "michael-dell.png", "tobi-lutke.png", "peter-steinberger.png", "dhh.png"
    ]
    const expectedFallbacks = [
      "JASON FRIED", "PATRICK COLLISON", "DREW HOUSTON", "JACK DORSEY",
      "BRENDAN IRIBE", "MATTHEW PRINCE", "MICHAEL DELL", "TOBI LÜTKE",
      "PETER STEINBERGER", "DHH"
    ]
    const game = makeGame()
    game.startRound(9)
    game.beginPlayForTest()
    game.clearRoundForTest()
    screenController = game
    const screens = createTemporaryObject(screensSubject, this)

    const grid = findChild(screens, "endingPortraitGrid")
    verify(grid !== null)
    compare(grid.columns, 5)
    for (let index = 0; index < 10; index++) {
      const portrait = findChild(screens, "endingPortrait" + index)
      const fallback = findChild(screens, "endingFallback" + index)
      const label = findChild(screens, "endingLabel" + index)
      verify(portrait !== null)
      verify(String(portrait.source).startsWith("file:"))
      verify(String(portrait.source).endsWith("/assets/portraits/" + expectedPortraits[index]))
      verify(fallback !== null)
      compare(fallback.text, expectedFallbacks[index])
      compare(label.text, expectedLabels[index])
    }

    compare(findChild(screens, "endingHeading").text, "$10M COMPLETE")
    compare(findChild(screens, "endingThanks").text, "THANK YOU, FOUNDING PATRONS")
    compare(findChild(screens, "endingLineOne").text,
      "Ten people backed a freer, more personal future for computing.")
    compare(findChild(screens, "endingLineTwo").text,
      "May their support help Linux grow bolder, more beautiful, and more open.")
    compare(findChild(screens, "endingCallToAction").text,
      "THE NEXT DESKTOP IS OURS TO BUILD.")
    const url = findChild(screens, "endingUrl")
    compare(url.text, "omarchy.org/news/2026/08/omacom-foundation-funding-hits-10m/")
    verify(!url.enabled)
    screens.destroy()
    wait(0)
  }
}
