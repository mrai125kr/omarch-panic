import QtQuick
import QtTest
import "../src"
import "../src/BoardEngine.js" as BoardEngine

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
        property var presentationPosition: null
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
        property var activeEffects: ({
          enemySlowMs: 5000, enemyFreezeMs: 0, playerSpeedMs: 0, playerSlowMs: 0
        })
        property var telegraphTarget: null
        property string telegraphKind: ""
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

  function test_static_and_dynamic_canvas_layers_are_distinct() {
    const gameCanvas = createTemporaryObject(subject, this)

    const staticCanvas = findChild(gameCanvas, "staticCanvas")
    const dynamicCanvas = findChild(gameCanvas, "dynamicCanvas")
    verify(staticCanvas !== null)
    verify(dynamicCanvas !== null)
    verify(staticCanvas !== dynamicCanvas)
    compare(staticCanvas.x, dynamicCanvas.x)
    compare(staticCanvas.y, dynamicCanvas.y)
    compare(staticCanvas.width, dynamicCanvas.width)
    compare(staticCanvas.height, dynamicCanvas.height)
  }

  function test_static_layer_dirty_predicate_tracks_board_and_claim_ratio() {
    const gameCanvas = createTemporaryObject(subject, this)
    const board = gameCanvas.controller.board

    verify(!gameCanvas.staticLayerDirty(board, 0, board, 0))
    verify(gameCanvas.staticLayerDirty(board, 0, {
      width: board.width, height: board.height, cells: board.cells
    }, 0))
    verify(gameCanvas.staticLayerDirty(board, 0, board, 0.01))
  }

  function test_rendered_player_prefers_controller_presentation_position() {
    const canvas = createTemporaryObject(subject, this)
    canvas.controller.presentationPosition = { x: 4.25, y: 1.5 }

    const position = canvas.renderedPlayer(canvas.controller.board)

    fuzzyCompare(position.x, 4.25, 0.0001)
    fuzzyCompare(position.y, 1.5, 0.0001)
  }

  function test_boundary_player_is_drawn_on_unclaimed_contour_not_claimed_cell_center() {
    const canvas = createTemporaryObject(subject, this)
    const board = {
      width: 5, height: 5,
      cells: [1,1,1,1,1,
              1,0,0,1,1,
              1,0,0,1,1,
              1,0,0,1,1,
              1,1,1,1,1],
      player: { x: 3, y: 2 }, mode: "boundary", trail: [], motion: null
    }
    canvas.controller.presentationPosition = { x: 3, y: 2 }

    const position = canvas.displayedPlayer(board)

    fuzzyCompare(position.x, 2.5, 0.0001)
    fuzzyCompare(position.y, 2, 0.0001)
  }

  function test_drawing_player_keeps_authoritative_trail_position() {
    const canvas = createTemporaryObject(subject, this)
    const board = {
      width: 5, height: 5,
      cells: [1,1,1,1,1,
              1,0,0,1,1,
              1,0,2,1,1,
              1,0,0,1,1,
              1,1,1,1,1],
      player: { x: 2, y: 2 }, mode: "drawing", trail: [{ x: 2, y: 2 }], motion: null
    }
    canvas.controller.presentationPosition = { x: 2.25, y: 2 }

    const position = canvas.displayedPlayer(board)

    fuzzyCompare(position.x, 2.25, 0.0001)
    fuzzyCompare(position.y, 2, 0.0001)
  }

  function test_hidden_boundary_corner_motion_stays_on_visible_straight_line() {
    const canvas = createTemporaryObject(subject, this)
    const board = {
      width: 6, height: 6,
      cells: [1,1,1,1,1,1,
              1,1,0,1,1,1,
              1,1,1,0,1,1,
              1,1,1,0,1,1,
              1,1,1,1,1,1,
              1,1,1,1,1,1],
      player: { x: 3, y: 1 }, mode: "boundary", trail: [],
      motion: { kind: "boundary", from: { x: 3, y: 1 },
        to: { x: 2, y: 3 }, t: 0.5 }
    }
    canvas.controller.presentationPosition = { x: 2.5, y: 2 }

    const position = canvas.displayedPlayer(board)

    fuzzyCompare(position.x, 2.5, 0.0001)
    fuzzyCompare(position.y, 2.25, 0.0001)
  }

  function test_committed_hidden_corner_keeps_smoothed_presentation_on_contour() {
    const canvas = createTemporaryObject(subject, this)
    const board = BoardEngine.createBoard(6, 6, 0, 3)
    for (let y = 1; y < 5; y++)
      for (let x = 1; x < 5; x++)
        BoardEngine.setCellForTest(board, x, y, BoardEngine.CLAIMED)
    BoardEngine.setCellForTest(board, 2, 1, BoardEngine.UNCLAIMED)
    BoardEngine.setCellForTest(board, 3, 2, BoardEngine.UNCLAIMED)
    BoardEngine.setCellForTest(board, 3, 3, BoardEngine.UNCLAIMED)
    board.player = { x: 3, y: 1 }
    verify(BoardEngine.stepPlayer(board, 0, 1, false).moved)
    compare(board.motion, null)
    canvas.controller.board = board
    canvas.controller.presentationPosition = { x: 2.5, y: 2 }

    const position = canvas.displayedPlayer(board)

    fuzzyCompare(position.x, 2.5, 0.0001)
    fuzzyCompare(position.y, 2.25, 0.0001)
  }

  function test_partial_trail_uses_presented_fractional_draw_endpoint() {
    const canvas = createTemporaryObject(subject, this)
    const board = {
      motion: { kind: "draw", from: { x: 2, y: 3 }, to: { x: 3, y: 3 }, t: 0.5 }
    }
    canvas.controller.presentationPosition = { x: 2.5, y: 3 }

    const segment = canvas.partialTrail(board)

    fuzzyCompare(segment.origin.x, 2, 0.0001)
    fuzzyCompare(segment.origin.y, 3, 0.0001)
    fuzzyCompare(segment.endpoint.x, 2.5, 0.0001)
    fuzzyCompare(segment.endpoint.y, 3, 0.0001)
    board.motion.kind = "boundary"
    compare(canvas.partialTrail(board), null)
  }

  function test_player_marker_is_dhh_avatar_with_two_cell_visual() {
    const gameCanvas = createTemporaryObject(subject, null)
    compare(gameCanvas.playerVisualCells, 2.0)
    const avatar = findChild(gameCanvas, "playerAvatarFrame")
    verify(avatar !== null)
    verify(avatar.visible)
    verify(String(avatar.avatarSource).endsWith("/assets/portraits/dhh.png"))
  }

  function test_player_visual_overflow_remains_clipped_at_outer_playfield_edges() {
    const gameCanvas = createTemporaryObject(subject, null)
    const avatar = findChild(gameCanvas, "playerAvatarFrame")
    const playerClip = findChild(gameCanvas, "playerPlayfieldClip")
    const dynamicCanvas = findChild(gameCanvas, "dynamicCanvas")

    verify(avatar !== null)
    verify(playerClip !== null)
    verify(dynamicCanvas !== null)
    verify(playerClip.clip)
    verify(avatar.parent === playerClip)
    compare(playerClip.x, dynamicCanvas.x)
    compare(playerClip.y, dynamicCanvas.y)
    compare(playerClip.width, dynamicCanvas.width)
    compare(playerClip.height, dynamicCanvas.height)

    gameCanvas.controller.presentationPosition = { x: 7, y: 5 }
    gameCanvas.controller.frameChanged()
    wait(0)
    verify(avatar.y + avatar.height > playerClip.height)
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

  function test_projectile_visual_depends_only_on_shot_kind() {
    const canvas = createTemporaryObject(subject, this)
    const expected = {
      "aimed": "arrow", "spread": "spread", "cross": "cross",
      "homing": "homing", "slow-field": "field", "x": "x"
    }
    const kinds = Object.keys(expected)
    for (let index = 0; index < kinds.length; index++) {
      const kind = kinds[index]
      compare(canvas.projectileVisual({ kind: kind }), expected[kind])
      canvas.controller.round = {
        bossProfile: kind === "cross" ? "spread" : "cross",
        name: "TEST", organization: "ORG", bio: "BIO", portrait: ""
      }
      compare(canvas.projectileVisual({ kind: kind }), expected[kind])
    }
  }

  function test_effect_hud_text_lists_active_timers_and_omits_inactive() {
    const canvas = createTemporaryObject(subject, this)
    const text = canvas.effectHudText({
      enemySlowMs: 1250, enemyFreezeMs: 0, playerSpeedMs: 3999, playerSlowMs: 1
    })
    verify(text.includes("ENEMY SLOW 1.3s"))
    verify(!text.includes("FREEZE"))
    verify(text.includes("SPEED 4.0s"))
    verify(text.includes("PLAYER SLOW 0.1s"))
    compare(canvas.effectHudText({
      enemySlowMs: 0, enemyFreezeMs: 0, playerSpeedMs: 0, playerSlowMs: 0
    }), "")
  }

  function test_telegraph_presentation_consumes_controller_target_and_kind() {
    const canvas = createTemporaryObject(subject, this)
    canvas.controller.telegraphTarget = { x: 4, y: 2 }
    canvas.controller.telegraphKind = "slow-field"

    const presentation = canvas.telegraphPresentation(
      canvas.controller.telegraphTarget, canvas.controller.telegraphKind, 7)

    compare(presentation.x, 4)
    compare(presentation.y, 2)
    compare(presentation.label, "SLOW FIELD")
    verify(presentation.pulse >= 0 && presentation.pulse <= 1)
    compare(canvas.telegraphPresentation(null, "aimed", 7), null)
  }

  function test_telegraph_pixel_layout_stays_inside_canvas_data() {
    return [
      { tag: "top", x: 100, y: 0, expectBelow: true },
      { tag: "left", x: 0, y: 60, expectBelow: false },
      { tag: "right", x: 200, y: 60, expectBelow: false },
      { tag: "bottom", x: 100, y: 120, expectBelow: false }
    ]
  }

  function test_telegraph_pixel_layout_stays_inside_canvas(data) {
    const canvas = createTemporaryObject(subject, this)
    const presentation = canvas.telegraphPresentation(
      { x: data.x, y: data.y }, "slow-field", 0)
    compare(presentation.label, "SLOW FIELD")

    const layout = canvas.telegraphPixelLayout(
      data.x, data.y, 10, 80, 12, 200, 120)

    verify(layout.crossLeft >= 0)
    verify(layout.crossRight <= 200)
    verify(layout.crossTop >= 0)
    verify(layout.crossBottom <= 120)
    verify(layout.labelLeft >= 0)
    verify(layout.labelRight <= 200)
    verify(layout.labelTop >= 0)
    verify(layout.labelBottom <= 120)
    compare(layout.labelBelow, data.expectBelow)
  }

  function test_effect_hud_occupies_band_above_playfield() {
    const gameCanvas = createTemporaryObject(subject, null)
    const effectHud = findChild(gameCanvas, "effectHud")
    const staticCanvas = findChild(gameCanvas, "staticCanvas")
    verify(effectHud !== null)
    verify(staticCanvas !== null)
    compare(effectHud.text, "ENEMY SLOW 5.0s")
    verify(effectHud.visible)

    const heights = [480, 500]
    for (let index = 0; index < heights.length; index++) {
      gameCanvas.height = heights[index]
      wait(0)
      verify(effectHud.y + effectHud.height <= staticCanvas.y,
        "effect HUD bottom " + (effectHud.y + effectHud.height)
          + " overlaps playfield top " + staticCanvas.y
          + " at height " + heights[index])
    }
  }
}
