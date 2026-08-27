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

  Component {
    id: integratedSubject
    Item {
      width: 800
      height: 480
      property alias controller: realController
      property alias canvas: realCanvas

      GameController {
        id: realController
        autoTick: false
      }

      GameCanvas {
        id: realCanvas
        anchors.fill: parent
        controller: realController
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

  function test_static_canvas_and_dynamic_scene_layer_are_distinct() {
    const gameCanvas = createTemporaryObject(subject, this)

    const staticCanvas = findChild(gameCanvas, "staticCanvas")
    const dynamicLayer = findChild(gameCanvas, "dynamicLayer")
    verify(staticCanvas !== null)
    verify(dynamicLayer !== null)
    verify(staticCanvas !== dynamicLayer)
    compare(staticCanvas.x, dynamicLayer.x)
    compare(staticCanvas.y, dynamicLayer.y)
    compare(staticCanvas.width, dynamicLayer.width)
    compare(staticCanvas.height, dynamicLayer.height)
  }

  function test_moving_hazards_use_persistent_scene_graph_layer() {
    const gameCanvas = createTemporaryObject(subject, this)
    gameCanvas.controller.boss = {
      kind: "boss", x: 10, y: 3, vx: 1, vy: 0, speed: 7
    }
    gameCanvas.controller.minorEnemies = [{
      kind: "minor", x: 5, y: 2, vx: 0, vy: 1, speed: 8
    }]
    gameCanvas.controller.projectiles = [{
      kind: "aimed", x: 8, y: 3, vx: 1, vy: 0, speed: 9
    }]
    gameCanvas.controller.frameChanged()
    wait(0)

    const dynamicLayer = findChild(gameCanvas, "dynamicLayer")
    const bossSprite = findChild(gameCanvas, "bossSprite")
    const minorSprite = findChild(gameCanvas, "minorSprite")
    const projectileSprite = findChild(gameCanvas, "projectileSprite")

    verify(dynamicLayer !== null)
    compare(findChild(gameCanvas, "dynamicCanvas"), null)
    verify(bossSprite !== null && gameCanvas._bossRenderVisible,
      "boss scene state: " + JSON.stringify({
        hasSprite: bossSprite !== null,
        spriteVisible: bossSprite ? bossSprite.visible : null,
        renderVisible: gameCanvas._bossRenderVisible,
        controllerBoss: !!gameCanvas.controller.boss,
        frameRevision: gameCanvas._frameRevision
      }))
    verify(minorSprite !== null)
    verify(projectileSprite !== null)
  }

  function test_three_minutes_of_dynamic_updates_keep_existing_objects_alive() {
    const gameCanvas = createTemporaryObject(subject, this)
    const boss = { kind: "boss", x: 10, y: 3, vx: 1, vy: 0, speed: 7 }
    const minor = { kind: "minor", x: 5, y: 2, vx: 0, vy: 1, speed: 8 }
    const shot = { kind: "aimed", x: 8, y: 3, vx: 1, vy: 0, speed: 9 }
    gameCanvas.controller.boss = boss
    gameCanvas.controller.minorEnemies = [minor]
    gameCanvas.controller.frameChanged()
    wait(0)
    const bossSprite = findChild(gameCanvas, "bossSprite")
    const minorSprite = findChild(gameCanvas, "minorSprite")

    gameCanvas.controller.projectiles = [shot]
    gameCanvas.controller.frameChanged()
    wait(0)
    const projectileSprite = findChild(gameCanvas, "projectileSprite")
    const initialBossX = bossSprite.x
    const initialMinorY = minorSprite.y
    const initialProjectileX = projectileSprite.x
    const initialProjectileHeading = projectileSprite.headingDegrees
    for (let frame = 0; frame < 10800; frame++) {
      boss.x += 0.001
      minor.y += 0.001
      shot.x += 0.001
      if (frame === 5400) {
        shot.vx = 0
        shot.vy = 1
      }
      gameCanvas.controller.frameChanged()
    }
    wait(0)

    verify(bossSprite !== null)
    verify(minorSprite !== null)
    verify(projectileSprite !== null)
    verify(findChild(gameCanvas, "bossSprite") === bossSprite)
    verify(findChild(gameCanvas, "minorSprite") === minorSprite)
    verify(findChild(gameCanvas, "projectileSprite") === projectileSprite)
    verify(bossSprite.x > initialBossX,
      "boss render x: " + JSON.stringify({
        initial: initialBossX, current: bossSprite.x,
        renderX: gameCanvas._bossRenderX, controllerX: boss.x,
        frameRevision: gameCanvas._frameRevision
      }))
    verify(minorSprite.y > initialMinorY,
      "minor delegate must follow in-place enemy motion")
    verify(projectileSprite.x > initialProjectileX,
      "projectile delegate must follow in-place shot motion")
    verify(projectileSprite.headingDegrees > initialProjectileHeading + 45,
      "projectile heading must follow in-place velocity changes")
  }

  function test_real_controller_minor_visible_position_follows_simulation() {
    const rig = createTemporaryObject(integratedSubject, this)
    const game = rig.controller
    game.startCampaign()
    game.beginPlayForTest()
    game.stage.boss.x = 100
    game.stage.boss.y = 60
    game.stage.boss.speed = 0
    game.stage.boss.redirectMs = 100000
    const minor = game.stage.minors[0]
    minor.x = 20
    minor.y = 20
    minor.vx = 1
    minor.vy = 0
    minor.speed = 4
    minor.redirectMs = 100000
    game.stage.minors.splice(1)
    game.stage.redirectRate = 0
    game.stage.pursuitStrength = 0
    game.advance(100)
    wait(0)

    const dynamicLayer = findChild(rig.canvas, "dynamicLayer")
    const minorSprite = findChild(rig.canvas, "minorSprite")
    verify(dynamicLayer !== null)
    verify(minorSprite !== null)
    const simulationXBefore = minor.x
    const visibleXBefore = minorSprite.x

    game.advance(200)
    wait(0)

    verify(minor.x > simulationXBefore + 0.5,
      "fixture must move the authoritative minor")
    verify(minorSprite.x > visibleXBefore + 1,
      "visible minor must move when the real controller advances it")
    fuzzyCompare(minorSprite.x,
      (minor.x + 0.5) * dynamicLayer.cellWidth - minorSprite.width / 2,
      0.0001)
  }

  function test_projectile_delegate_follows_in_place_position_and_heading() {
    const gameCanvas = createTemporaryObject(subject, this)
    const shot = { kind: "homing", x: 8, y: 3, vx: 1, vy: 0, speed: 9 }
    gameCanvas.controller.projectiles = [shot]
    gameCanvas.controller.frameChanged()
    wait(0)

    const projectileSprite = findChild(gameCanvas, "projectileSprite")
    verify(projectileSprite !== null)
    const initialX = projectileSprite.x
    const initialHeading = projectileSprite.headingDegrees
    shot.x += 2
    shot.vx = 0
    shot.vy = 1
    gameCanvas.controller.frameChanged()
    wait(0)

    verify(projectileSprite.x > initialX + 1,
      "projectile position must follow the current shot object: "
      + JSON.stringify({ initial: initialX, current: projectileSprite.x,
        shotX: shot.x, roleX: projectileSprite.shotX,
        frameRevision: gameCanvas._frameRevision }))
    verify(projectileSprite.headingDegrees > initialHeading + 45,
      "homing projectile heading must follow current velocity")
  }

  function test_real_controller_field_item_spawn_becomes_visible() {
    const rig = createTemporaryObject(integratedSubject, this)
    const game = rig.controller
    game.startCampaign()
    game.beginPlayForTest()
    const fieldItem = findChild(rig.canvas, "fieldItemSprite")
    verify(fieldItem !== null)
    verify(!fieldItem.visible)

    game.stage.item = { kind: "time", x: 12, y: 10 }
    game.advance(game.fixedStepMilliseconds)
    wait(0)

    verify(game.fieldItem !== null,
      "controller must publish an in-place stage item spawn")
    verify(fieldItem.itemKind.length > 0,
      "field item delegate must become visible after a stage item spawn: "
      + JSON.stringify({ controllerItem: game.fieldItem,
        renderKind: rig.canvas._fieldItemRenderKind,
        itemKind: fieldItem.itemKind,
        frameRevision: rig.canvas._frameRevision }))
    compare(fieldItem.text, "+10")
  }

  function test_in_place_effect_changes_refresh_enemy_and_player_colors() {
    const gameCanvas = createTemporaryObject(subject, this)
    const effects = {
      enemySlowMs: 0, enemyFreezeMs: 0, playerSpeedMs: 0, playerSlowMs: 0
    }
    gameCanvas.controller.boss = {
      kind: "boss", x: 10, y: 3, vx: 1, vy: 0, speed: 7
    }
    gameCanvas.controller.activeEffects = effects
    gameCanvas.controller.frameChanged()
    wait(0)

    const bossSprite = findChild(gameCanvas, "bossSprite")
    const playerAvatar = findChild(gameCanvas, "playerAvatarFrame")
    verify(bossSprite !== null)
    verify(playerAvatar !== null)
    const initialBossColor = String(bossSprite.hostileColor)
    const initialPlayerColor = String(playerAvatar.border.color)

    effects.enemyFreezeMs = 5000
    effects.playerSlowMs = 2500
    gameCanvas.controller.frameChanged()
    wait(0)

    verify(String(bossSprite.hostileColor) !== initialBossColor,
      "boss color must follow current freeze state: " + JSON.stringify({
        initial: String(initialBossColor), current: String(bossSprite.hostileColor),
        sourceMs: effects.enemyFreezeMs,
        renderMs: gameCanvas._enemyFreezeRenderMs,
        frameRevision: gameCanvas._frameRevision
      }))
    verify(String(playerAvatar.border.color) !== initialPlayerColor,
      "player border must follow current slow state")
  }

  function test_dynamic_membership_churn_updates_rows_without_recreating_survivors() {
    const gameCanvas = createTemporaryObject(subject, this)
    const minors = [
      { kind: "minor", x: 1, y: 2 },
      { kind: "minor", x: 3, y: 4 },
      { kind: "minor", x: 5, y: 6 }
    ]
    const shots = [
      { kind: "aimed", x: 7, y: 8, vx: 1, vy: 0, radius: 0 },
      { kind: "cross", x: 9, y: 10, vx: 0, vy: 1, radius: 0 },
      { kind: "homing", x: 11, y: 12, vx: -1, vy: 0, radius: 0 }
    ]
    gameCanvas.controller.minorEnemies = minors
    gameCanvas.controller.projectiles = shots
    gameCanvas.controller.frameChanged()
    wait(0)

    const minorRepeater = findChild(gameCanvas, "minorRepeater")
    const projectileRepeater = findChild(gameCanvas, "projectileRepeater")
    verify(minorRepeater !== null)
    verify(projectileRepeater !== null)
    compare(minorRepeater.count, 3)
    compare(projectileRepeater.count, 3)
    const survivingMinor = minorRepeater.itemAt(0)
    const replacedMinorDelegate = minorRepeater.itemAt(1)
    const survivingProjectile = projectileRepeater.itemAt(0)
    const replacedProjectileDelegate = projectileRepeater.itemAt(1)

    minors[1] = { kind: "minor", x: 30, y: 40 }
    shots[1] = { kind: "x", x: 50, y: 60, vx: 0, vy: -1, radius: 0 }
    gameCanvas.controller.frameChanged()
    wait(0)

    verify(minorRepeater.itemAt(0) === survivingMinor)
    verify(minorRepeater.itemAt(1) === replacedMinorDelegate)
    compare(minorRepeater.itemAt(1).entityX, 30)
    verify(projectileRepeater.itemAt(0) === survivingProjectile)
    verify(projectileRepeater.itemAt(1) === replacedProjectileDelegate)
    compare(projectileRepeater.itemAt(1).shotKind, "x")
    compare(projectileRepeater.itemAt(1).shotY, 60)

    minors.splice(0, 1)
    shots.splice(0, 1)
    gameCanvas.controller.frameChanged()
    wait(0)
    compare(minorRepeater.count, 2)
    compare(projectileRepeater.count, 2)
    compare(minorRepeater.itemAt(0).entityX, 30)
    compare(projectileRepeater.itemAt(0).shotKind, "x")

    minors.push({ kind: "minor", x: 70, y: 71 })
    shots.push({ kind: "slow-field", x: 72, y: 73,
      vx: 0, vy: 0, radius: 2.5 })
    gameCanvas.controller.frameChanged()
    wait(0)
    compare(minorRepeater.count, 3)
    compare(projectileRepeater.count, 3)
    compare(minorRepeater.itemAt(2).entityY, 71)
    compare(projectileRepeater.itemAt(2).shotRadius, 2.5)
  }

  function test_real_controller_emitted_missile_moves_visible_delegate() {
    const rig = createTemporaryObject(integratedSubject, this)
    const game = rig.controller
    game.startCampaign()
    game.beginPlayForTest()
    game.stage.minors.splice(0)
    game.stage.boss.x = 90
    game.stage.boss.y = 50
    game.stage.boss.speed = 0
    game.stage.boss.redirectMs = 100000
    game.stage.attackElapsedMs = game.stage.attackIntervalMs - 10
    game.advance(20)
    wait(0)

    const projectileRepeater = findChild(rig.canvas, "projectileRepeater")
    verify(projectileRepeater !== null)
    compare(game.projectiles.length, 1)
    compare(projectileRepeater.count, 1)
    const projectileSprite = projectileRepeater.itemAt(0)
    const shot = game.projectiles[0]
    const shotXBefore = shot.x
    const shotYBefore = shot.y
    const spriteXBefore = projectileSprite.x
    const spriteYBefore = projectileSprite.y

    game.advance(200)
    wait(0)

    verify(Math.abs(shot.x - shotXBefore) + Math.abs(shot.y - shotYBefore) > 0.5,
      "fixture must move the emitted missile")
    verify(Math.abs(projectileSprite.x - spriteXBefore)
      + Math.abs(projectileSprite.y - spriteYBefore) > 1,
      "visible missile must follow real emitted-missile motion")
    verify(projectileRepeater.itemAt(0) === projectileSprite)
  }

  function test_real_controller_item_removal_and_effect_expiry_refresh_scene_state() {
    const rig = createTemporaryObject(integratedSubject, this)
    const game = rig.controller
    game.startCampaign()
    game.beginPlayForTest()
    game.stage.item = { kind: "enemy-freeze", x: 12, y: 10 }
    game.stage.effects.enemyFreezeMs = 100
    game.advance(game.fixedStepMilliseconds)
    wait(0)
    const fieldItem = findChild(rig.canvas, "fieldItemSprite")
    compare(fieldItem.itemKind, "enemy-freeze")
    verify(rig.canvas._enemyFreezeRenderMs > 0)

    game.stage.item = null
    game.advance(150)
    wait(0)

    compare(game.fieldItem, null)
    compare(fieldItem.itemKind, "")
    compare(rig.canvas._enemyFreezeRenderMs, 0)
  }

  function test_trail_and_hazards_render_in_scene_graph_above_threaded_static_canvas() {
    const gameCanvas = createTemporaryObject(subject, this)
    const staticCanvas = findChild(gameCanvas, "staticCanvas")
    const dynamicLayer = findChild(gameCanvas, "dynamicLayer")
    const trailLayer = findChild(gameCanvas, "trailLayer")

    compare(staticCanvas.renderStrategy, Canvas.Threaded)
    verify(dynamicLayer !== null)
    compare(findChild(gameCanvas, "dynamicCanvas"), null)
    verify(trailLayer !== null)
    verify(trailLayer.parent === gameCanvas)
    verify(trailLayer.z > staticCanvas.z)
    verify(trailLayer.z < dynamicLayer.z)
  }

  function containsVisibleText(item, pattern) {
    if (item && item.visible && typeof item.text === "string"
        && pattern.test(item.text)) return true
    const children = item && item.children ? item.children : []
    for (let index = 0; index < children.length; index++)
      if (containsVisibleText(children[index], pattern)) return true
    return false
  }

  function test_live_hud_uses_revealed_percentage_without_claim_copy() {
    const gameCanvas = createTemporaryObject(subject, null)
    gameCanvas.controller.claimRatio = 0.42
    const revealedHud = findChild(gameCanvas, "revealedHud")

    verify(revealedHud !== null)
    verify(revealedHud.visible)
    compare(revealedHud.text, "REVEALED 42%")
    verify(!containsVisibleText(gameCanvas, /^CLAIM(?:ED)? 42%$/))
  }

  function test_static_layer_dirty_predicate_tracks_board_and_claim_ratio() {
    const gameCanvas = createTemporaryObject(subject, this)
    const board = gameCanvas.controller.board

    verify(!gameCanvas.staticLayerDirty(board, 0, 3, board, 0, 3))
    verify(gameCanvas.staticLayerDirty(board, 0, 3, {
      width: board.width, height: board.height, cells: board.cells
    }, 0, 3))
    verify(gameCanvas.staticLayerDirty(board, 0, 3, board, 0.01, 3))
    verify(gameCanvas.staticLayerDirty(board, 0, 3, board, 0, 4))
  }

  function test_rendered_player_prefers_controller_presentation_position() {
    const canvas = createTemporaryObject(subject, this)
    canvas.controller.presentationPosition = { x: 4.25, y: 1.5 }

    const position = canvas.renderedPlayer(canvas.controller.board)

    fuzzyCompare(position.x, 4.25, 0.0001)
    fuzzyCompare(position.y, 1.5, 0.0001)
  }

  function test_canvas_boundary_segments_match_concave_checkerboard_contour() {
    const canvas = createTemporaryObject(subject, this)
    const board = BoardEngine.createBoard(7, 7, 0, 3)
    for (let y = 1; y < 6; y++)
      for (let x = 1; x < 6; x++)
        if ((x + y) % 2 === 0)
          BoardEngine.setCellForTest(board, x, y, BoardEngine.CLAIMED)
    BoardEngine.rebuildContour(board)

    canvas.ensureTopology(board)

    compare(canvas._boundarySegments.length, board.contour.segments.length)
    for (let index = 0; index < board.contour.segments.length; index++) {
      const actual = canvas._boundarySegments[index]
      const expected = board.contour.segments[index]
      compare(actual[0], expected.x1)
      compare(actual[1], expected.y1)
      compare(actual[2], expected.x2)
      compare(actual[3], expected.y2)
    }
  }

  function test_static_topology_refreshes_when_revision_changes_in_place() {
    const canvas = createTemporaryObject(subject, this)
    const board = BoardEngine.createBoard(7, 7, 0, 3)
    canvas.ensureTopology(board)
    const initialCount = canvas._boundarySegments.length

    BoardEngine.setCellForTest(board, 2, 2, BoardEngine.CLAIMED)
    BoardEngine.rebuildContour(board)
    canvas.ensureTopology(board)

    verify(canvas._boundarySegments.length > initialCount)
    compare(canvas._cachedTopologyRevision, board.topologyRevision)
  }

  function test_displayed_boundary_player_equals_engine_position_at_segment_offsets() {
    const canvas = createTemporaryObject(subject, this)
    const board = BoardEngine.createBoard(7, 7, 0, 3)
    const segmentIndex = board.boundary.segmentIndex
    const offsets = [0, 0.5, 1]
    canvas.controller.presentationPosition = null

    for (let index = 0; index < offsets.length; index++) {
      BoardEngine.setBoundaryPositionForTest(board, segmentIndex, offsets[index])
      const actual = canvas.displayedPlayer(board)
      const expected = BoardEngine.playerPosition(board)
      fuzzyCompare(actual.x, expected.x, 0.000001)
      fuzzyCompare(actual.y, expected.y, 0.000001)
    }
  }

  function test_avatar_pixel_center_matches_canonical_segment_offsets() {
    const canvas = createTemporaryObject(subject, null)
    const board = BoardEngine.createBoard(8, 6, 0, 2)
    const segmentIndex = board.boundary.segmentIndex
    const offsets = [0, 0.5, 1]
    const avatar = findChild(canvas, "playerAvatarFrame")
    const playerClip = findChild(canvas, "playerPlayfieldClip")
    verify(avatar !== null)
    verify(playerClip !== null)
    canvas.controller.board = board
    canvas.controller.presentationPosition = null

    for (let index = 0; index < offsets.length; index++) {
      BoardEngine.setBoundaryPositionForTest(board, segmentIndex, offsets[index])
      canvas.controller.frameChanged()
      wait(0)
      const position = BoardEngine.playerPosition(board)
      fuzzyCompare(avatar.x + avatar.width / 2,
        position.x * playerClip.width / board.width, 0.0001)
      fuzzyCompare(avatar.y + avatar.height / 2,
        position.y * playerClip.height / board.height, 0.0001)
    }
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

  function test_long_straight_trail_uses_one_render_segment() {
    const canvas = createTemporaryObject(subject, this)
    const board = BoardEngine.createBoard(120, 68, 0, 34)
    BoardEngine.advancePlayer(board, 1, 0, 90, true)

    const segments = canvas.renderTrailSegments(board)
    const player = BoardEngine.playerPosition(board)

    compare(segments.length, 1)
    fuzzyCompare(segments[0].x2, player.x, 0.000001)
    fuzzyCompare(segments[0].y2, player.y, 0.000001)
  }

  function test_long_turning_trail_cost_tracks_turns_not_cells() {
    const canvas = createTemporaryObject(subject, this)
    const board = BoardEngine.createBoard(120, 68, 0, 34)
    BoardEngine.advancePlayer(board, 1, 0, 20, true)
    BoardEngine.advancePlayer(board, 0, 1, 20, true)

    const segments = canvas.renderTrailSegments(board)
    const player = BoardEngine.playerPosition(board)

    compare(segments.length, 2)
    fuzzyCompare(segments[1].x2, player.x, 0.000001)
    fuzzyCompare(segments[1].y2, player.y, 0.000001)
  }

  function test_long_trail_shape_is_cached_while_presented_endpoint_moves() {
    const canvas = createTemporaryObject(subject, this)
    const board = BoardEngine.createBoard(120, 68, 0, 34)
    BoardEngine.advancePlayer(board, 1, 0, 90, true)
    canvas.controller.board = board
    const player = BoardEngine.playerPosition(board)
    canvas.controller.presentationPosition = { x: player.x - 0.25, y: player.y }

    const first = canvas.renderTrailSegments(board)
    const builds = canvas._trailGeometryCache.buildCount
    let second = first
    for (let frame = 0; frame < 600; frame++) {
      canvas.controller.presentationPosition = {
        x: player.x - 0.25 + frame * 0.00025, y: player.y
      }
      second = canvas.renderTrailSegments(board)
    }

    compare(builds, 1)
    compare(canvas._trailGeometryCache.buildCount, builds)
    fuzzyCompare(first[first.length - 1].x2, player.x - 0.25, 0.000001)
    fuzzyCompare(second[second.length - 1].x2,
      player.x - 0.25 + 599 * 0.00025, 0.000001)
  }

  function test_trail_endpoint_uses_same_presentation_position_as_avatar() {
    const canvas = createTemporaryObject(subject, this)
    const board = BoardEngine.createBoard(120, 68, 0, 34)
    BoardEngine.advancePlayer(board, 1, 0, 20, true)
    const player = BoardEngine.playerPosition(board)
    canvas.controller.presentationPosition = { x: player.x - 0.25, y: player.y }

    const segments = canvas.renderTrailSegments(board)
    const endpoint = segments[segments.length - 1]

    fuzzyCompare(endpoint.x2, canvas.controller.presentationPosition.x, 0.000001)
    fuzzyCompare(endpoint.y2, canvas.controller.presentationPosition.y, 0.000001)
  }

  function test_rendered_trail_delegate_endpoint_updates_every_frame() {
    const canvas = createTemporaryObject(subject, this)
    const board = BoardEngine.createBoard(120, 68, 0, 34)
    BoardEngine.advancePlayer(board, 1, 0, 20, true)
    const player = BoardEngine.playerPosition(board)
    canvas.controller.board = board
    canvas.controller.presentationPosition = { x: player.x - 0.4, y: player.y }
    canvas.controller.frameChanged()
    wait(0)

    const layer = findChild(canvas, "trailLayer")
    const segment = findChild(canvas, "trailSegment")
    verify(layer !== null)
    verify(segment !== null)
    const firstEndpoint = segment.x + segment.width - layer.thickness / 2

    for (let frame = 1; frame <= 10800; frame++) {
      canvas.controller.presentationPosition = {
        x: player.x - 0.4 + 0.3 * frame / 10800,
        y: player.y
      }
      canvas.controller.frameChanged()
    }
    wait(0)
    const secondEndpoint = segment.x + segment.width - layer.thickness / 2

    verify(findChild(canvas, "trailSegment") === segment,
      "three minutes of render updates must retain the live trail delegate")
    verify(secondEndpoint > firstEndpoint + 0.1,
      "the visible trail delegate must follow the avatar within the same frame: "
      + JSON.stringify({ first: firstEndpoint, second: secondEndpoint,
        endX: segment.endX, index: segment.index,
        live: segment.liveEndpoint, segmentCount: layer.segments.length,
        presentedX: canvas.controller.presentationPosition.x }))
    fuzzyCompare(secondEndpoint,
      canvas.controller.presentationPosition.x * layer.cellWidth, 0.0001)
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
    const dynamicLayer = findChild(gameCanvas, "dynamicLayer")

    verify(avatar !== null)
    verify(playerClip !== null)
    verify(dynamicLayer !== null)
    verify(playerClip.clip)
    verify(avatar.parent === playerClip)
    compare(playerClip.x, dynamicLayer.x)
    compare(playerClip.y, dynamicLayer.y)
    compare(playerClip.width, dynamicLayer.width)
    compare(playerClip.height, dynamicLayer.height)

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
    gameCanvas.controller.board.mode = "drawing"
    gameCanvas.controller.board.motion = {
      kind: "draw", from: { x: 0.5, y: 2.5 }, to: { x: 1.5, y: 2.5 }, t: 0.5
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

  function test_telegraph_draws_live_aim_line_from_boss_to_target() {
    const canvas = createTemporaryObject(subject, this)
    canvas.controller.boss = {
      kind: "boss", x: 1, y: 1, vx: 1, vy: 0, speed: 7
    }
    canvas.controller.telegraphTarget = { x: 6, y: 4 }
    canvas.controller.telegraphKind = "aimed"
    canvas.controller.frameChanged()
    wait(0)

    const dynamicLayer = findChild(canvas, "dynamicLayer")
    const aimLine = findChild(canvas, "telegraphAimLine")
    verify(dynamicLayer !== null)
    verify(aimLine !== null,
      "attack telegraph must retain the boss-to-target aim line")
    verify(aimLine.lineLength > 0)
    fuzzyCompare(aimLine.originX,
      (canvas._bossRenderX + 0.5) * dynamicLayer.cellWidth, 0.0001)
    fuzzyCompare(aimLine.originY,
      (canvas._bossRenderY + 0.5) * dynamicLayer.cellHeight, 0.0001)
    const rawTargetX = (canvas.controller.telegraphTarget.x + 0.5)
      * dynamicLayer.cellWidth
    const rawTargetY = (canvas.controller.telegraphTarget.y + 0.5)
      * dynamicLayer.cellHeight
    const expectedTarget = canvas.telegraphPixelLayout(
      rawTargetX, rawTargetY, findChild(canvas, "telegraphLayer").markerRadius,
      0, 0, dynamicLayer.width, dynamicLayer.height)
    fuzzyCompare(aimLine.targetX, expectedTarget.centerX, 0.0001)
    fuzzyCompare(aimLine.targetY, expectedTarget.centerY, 0.0001)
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
