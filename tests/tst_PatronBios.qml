import QtQuick
import QtQuick.Window
import QtTest
import "../src"

TestCase {
  id: testCase
  name: "PatronBios"
  when: windowShown

  property var canvasController: null

  Component {
    id: canvasSubject
    Window {
      width: 1200
      height: 750
      visible: true
      GameCanvas {
        anchors.fill: parent
        controller: testCase.canvasController
      }
    }
  }

  function makeController() {
    return createTemporaryQmlObject(`
      import QtQuick
      QtObject {
        property string state: "playing"
        property int roundIndex: 0
        property var round: ({
          name: "Jason Fried",
          organization: "37signals",
          bio: "Cofounder and CEO of 37signals, the company behind Basecamp and HEY.",
          portrait: "jason-fried.png"
        })
        property var board: ({
          width: 4, height: 4,
          cells: [1,1,1,1, 1,0,0,1, 1,0,0,1, 1,1,1,1],
          player: ({ x: 0, y: 1 }), mode: "boundary", trail: [],
          lastDirection: ({ x: 0, y: 0 }), boundaryPaths: []
        })
        property real claimRatio: 0
        property real secondsRemaining: 82
        property bool hudWarning: false
        property int lives: 3
        property bool showControlHint: true
        property var boss: null
        property var minorEnemies: []
        property var projectiles: []
        property var fieldItem: null
        property var activeEffects: ({})
        property real _movementProgress: 0
        signal frameChanged()
        function _activeDirection() { return null }
      }
    `, testCase)
  }

  function test_play_biography_waits_for_first_claim_and_preserves_play_state() {
    const controller = makeController()
    canvasController = controller
    const canvas = createTemporaryObject(canvasSubject, this)
    const panel = findChild(canvas, "gameplayBioPanel")
    verify(panel !== null)
    verify(!panel.visible)
    compare(controller.state, "playing")

    controller.claimRatio = 0.01
    tryCompare(panel, "visible", true)
    compare(findChild(canvas, "gameplayBioName").text, "JASON FRIED · 37signals")
    compare(findChild(canvas, "gameplayBioText").text,
      "Cofounder and CEO of 37signals, the company behind Basecamp and HEY.")
    compare(controller.state, "playing")
    canvas.destroy()
    wait(0)
    canvasController = null
  }

  function test_retraction_status_takes_priority_over_play_biography() {
    const controller = makeController()
    controller.claimRatio = 0.01
    canvasController = controller
    const canvas = createTemporaryObject(canvasSubject, this)
    const panel = findChild(canvas, "gameplayBioPanel")
    verify(panel.visible)

    const retractingBoard = Object.assign({}, controller.board)
    retractingBoard.mode = "retracting"
    controller.board = retractingBoard
    tryCompare(panel, "visible", false)
    compare(controller.state, "playing")

    const boundaryBoard = Object.assign({}, controller.board)
    boundaryBoard.mode = "boundary"
    controller.board = boundaryBoard
    tryCompare(panel, "visible", true)
    canvas.destroy()
    wait(0)
    canvasController = null
  }
}
