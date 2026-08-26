import QtQuick
import QtTest
import "../src"

TestCase {
  name: "GameCanvas"

  Component {
    id: subject
    GameCanvas {
      controller: QtObject {
        property var board: null
        property var round: null
        property string state: "playing"
        property int roundIndex: 0
        property real claimRatio: 0
        property real secondsRemaining: 10
        property bool hudWarning: false
        property int lives: 3
        property bool showControlHint: false
        property var primaryEnemies: []
        property var sparks: []
        signal frameChanged()
      }
    }
  }

  function test_rendered_player_uses_authoritative_board_motion() {
    const canvas = createTemporaryObject(subject, this)
    const board = {
      player: { x: 2, y: 3 },
      motion: { kind: "backtrack", from: { x: 2, y: 3 }, to: { x: 1, y: 3 }, t: 0.25 }
    }
    const position = canvas.renderedPlayer(board)
    fuzzyCompare(position.x, 1.75, 0.0001)
    fuzzyCompare(position.y, 3, 0.0001)
  }
}
