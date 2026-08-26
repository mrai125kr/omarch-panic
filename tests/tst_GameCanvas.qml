import QtQuick
import QtTest
import "../src"

TestCase {
  name: "GameCanvas"
  when: windowShown

  Component {
    id: subject
    GameCanvas {
      width: 800
      height: 480
      controller: QtObject {
        property var board: ({
          width: 8, height: 6,
          cells: [1,1,1,1,1,1,1,1,
                  1,0,0,0,0,0,0,1,
                  1,0,0,0,0,0,0,1,
                  1,0,0,0,0,0,0,1,
                  1,0,0,0,0,0,0,1,
                  1,1,1,1,1,1,1,1],
          player: ({ x: 0, y: 2 }), mode: "boundary", trail: [],
          lastDirection: ({ x: 0, y: 0 }), boundaryPaths: []
        })
        property var round: null
        property string state: "playing"
        property int roundIndex: 0
        property real claimRatio: 0
        property real secondsRemaining: 10
        property bool hudWarning: false
        property int lives: 3
        property bool showControlHint: false
        property var boss: null
        property var minorEnemies: []
        property var projectiles: []
        property var fieldItem: null
        property var activeEffects: ({})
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

  function test_player_marker_is_dhh_avatar_with_two_cell_visual() {
    const gameCanvas = createTemporaryObject(subject, null)
    compare(gameCanvas.playerVisualCells, 2.0)
    const avatar = findChild(gameCanvas, "playerAvatarFrame")
    verify(avatar !== null)
    verify(avatar.visible)
    verify(String(avatar.avatarSource).endsWith("/assets/portraits/dhh.png"))
  }

  function test_player_marker_refreshes_after_nested_motion_changes() {
    const gameCanvas = createTemporaryObject(subject, null)
    const avatar = findChild(gameCanvas, "playerAvatarFrame")
    verify(avatar !== null)
    const initialX = avatar.x
    gameCanvas.controller.board.motion = {
      kind: "advance", from: { x: 0, y: 2 }, to: { x: 1, y: 2 }, t: 0.5
    }
    gameCanvas.controller.frameChanged()
    tryVerify(function() { return avatar.x > initialX })
  }
}
