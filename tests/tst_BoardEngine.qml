import QtQuick
import QtTest
import "../src/BoardEngine.js" as BoardEngine

TestCase {
  name: "BoardEngine"

  function verifyBoardCreationThrows(width, height, startX, startY) {
    let threw = false
    try {
      BoardEngine.createBoard(width, height, startX, startY)
    } catch (error) {
      threw = true
    }
    verify(threw)
  }

  function test_outer_border_is_claimed() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    compare(BoardEngine.cellAt(board, 0, 0), BoardEngine.CLAIMED)
    compare(BoardEngine.cellAt(board, 11, 7), BoardEngine.CLAIMED)
    compare(BoardEngine.cellAt(board, 5, 4), BoardEngine.UNCLAIMED)
  }

  function test_boundary_and_draw_movement() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    verify(!BoardEngine.stepPlayer(board, 1, 0).moved)
    verify(BoardEngine.stepPlayer(board, 0, -1).moved)
    BoardEngine.pressSpace(board)
    compare(board.mode, "boundary")
    verify(BoardEngine.stepPlayer(board, 1, 0, true).moved)
    compare(BoardEngine.cellAt(board, 1, 2), BoardEngine.TRAIL)
    compare(board.mode, "drawing")
  }

  function test_draw_intent_moves_along_boundary_then_enters_unclaimed() {
    const board = BoardEngine.createBoard(8, 6, 0, 3)
    const boundaryMove = BoardEngine.advancePlayer(board, 0, -1, 1, true)
    verify(boundaryMove.moved)
    compare(board.mode, "boundary")
    const drawMove = BoardEngine.advancePlayer(board, 1, 0, 1, true)
    verify(drawMove.moved)
    compare(board.mode, "drawing")
    compare(BoardEngine.cellAt(board, 1, 2), BoardEngine.TRAIL)
  }

  function test_space_release_on_boundary_disables_new_cut() {
    const board = BoardEngine.createBoard(8, 6, 0, 3)
    verify(!BoardEngine.advancePlayer(board, 1, 0, 1, false).moved)
    compare(board.mode, "boundary")
  }

  function perimeterClockwise(width, height) {
    const points = []
    for (let x = 0; x < width; x++) points.push({ x: x, y: 0 })
    for (let y = 1; y < height; y++) points.push({ x: width - 1, y: y })
    for (let x = width - 2; x >= 0; x--) points.push({ x: x, y: height - 1 })
    for (let y = height - 2; y > 0; y--) points.push({ x: 0, y: y })
    return points
  }

  function traversePerimeter(board, points, direction) {
    const startIndex = points.findIndex(function(point) {
      return point.x === board.player.x && point.y === board.player.y
    })
    verify(startIndex >= 0)
    for (let offset = 1; offset <= points.length; offset++) {
      const index = (startIndex + direction * offset + points.length * 2) % points.length
      const previous = board.player
      const target = points[index]
      const result = BoardEngine.stepPlayer(board, target.x - previous.x, target.y - previous.y)
      verify(result.moved)
      compare(board.player.x, target.x)
      compare(board.player.y, target.y)
    }
  }

  function test_fixed_border_traverses_all_corners_in_both_directions() {
    const clockwise = BoardEngine.createBoard(8, 6, 0, 3)
    const counterclockwise = BoardEngine.createBoard(8, 6, 0, 3)
    const perimeter = perimeterClockwise(8, 6)
    traversePerimeter(clockwise, perimeter, 1)
    traversePerimeter(counterclockwise, perimeter, -1)
  }

  function test_initial_spark_path_is_one_closed_adjacent_perimeter_with_corners() {
    const board = BoardEngine.createBoard(8, 6, 0, 3)
    const paths = BoardEngine.rebuildBoundaryPath(board)
    compare(paths.length, 1)
    const path = paths[0]
    compare(path.length, 24)
    const seen = ({})
    for (let index = 0; index < path.length; index++) {
      const point = path[index]
      const next = path[(index + 1) % path.length]
      compare(Math.abs(next.x - point.x) + Math.abs(next.y - point.y), 1)
      seen[point.x + "," + point.y] = true
    }
    verify(seen["0,0"])
    verify(seen["7,0"])
    verify(seen["7,5"])
    verify(seen["0,5"])
    compare(Object.keys(seen).length, path.length)
  }

  function test_rejects_direct_reverse_without_closing() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.stepPlayer(board, 1, 0, true)
    BoardEngine.stepPlayer(board, 1, 0, true)
    verify(!BoardEngine.stepPlayer(board, -1, 0).moved)
    verify(!BoardEngine.stepPlayer(board, 0, 1).closed)
  }

  function test_release_before_first_trail_cell_cancels_drawing() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.releaseSpace(board)

    compare(board.mode, "boundary")
    verify(!BoardEngine.stepPlayer(board, 1, 0).moved)
    compare(BoardEngine.cellAt(board, 1, 3), BoardEngine.UNCLAIMED)
  }

  function test_rejects_fractional_dimensions() {
    verifyBoardCreationThrows(4.5, 8, 0, 3)
    verifyBoardCreationThrows(12, 4.5, 0, 3)
  }

  function test_rejects_non_finite_dimensions() {
    verifyBoardCreationThrows(Infinity, 8, 0, 3)
    verifyBoardCreationThrows(12, NaN, 0, 3)
  }

  function test_rejects_out_of_bounds_start() {
    verifyBoardCreationThrows(12, 8, -1, 3)
    verifyBoardCreationThrows(12, 8, 12, 3)
  }

  function test_closure_reports_result_without_claimed_cell_in_trail() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.stepPlayer(board, 1, 0, true)
    BoardEngine.stepPlayer(board, 0, -1)
    BoardEngine.stepPlayer(board, 0, -1)

    const result = BoardEngine.stepPlayer(board, 0, -1)
    const trail = BoardEngine.trailCells(board)

    compare(result.moved, true)
    compare(result.closed, true)
    compare(result.hit, false)
    compare(result.reason, "closed")
    compare(board.mode, "boundary")
    compare(trail.length, 3)
    compare(trail[2].x, 1)
    compare(trail[2].y, 1)
  }

  function test_rejects_non_adjacent_active_trail_crossing() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.stepPlayer(board, 1, 0, true)
    BoardEngine.stepPlayer(board, 1, 0, true)
    BoardEngine.stepPlayer(board, 0, -1)
    BoardEngine.stepPlayer(board, -1, 0)

    const trailLength = BoardEngine.trailCells(board).length
    const result = BoardEngine.stepPlayer(board, 0, 1)

    verify(!result.moved)
    compare(board.player.x, 1)
    compare(board.player.y, 2)
    compare(BoardEngine.trailCells(board).length, trailLength)
  }

  function drawingBoard() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.stepPlayer(board, 1, 0, true)
    BoardEngine.stepPlayer(board, 1, 0)
    BoardEngine.stepPlayer(board, 1, 0)
    BoardEngine.stepPlayer(board, 1, 0)
    return board
  }

  function test_partial_first_edge_release_reverses_continuously_at_one_point_five() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.advancePlayer(board, 1, 0, 0.8, true)
    fuzzyCompare(BoardEngine.playerPosition(board).x, 0.8, 0.0001)

    BoardEngine.releaseSpace(board)
    compare(board.mode, "retracting")
    BoardEngine.advanceRetraction(board, 0.2)
    fuzzyCompare(BoardEngine.playerPosition(board).x, 0.5, 0.0001)
    compare(board.trail.length, 0)
  }

  function test_repress_during_partial_draw_has_no_jump_and_resumes_same_edge() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.advancePlayer(board, 1, 0, 0.8, true)
    BoardEngine.releaseSpace(board)
    BoardEngine.advanceRetraction(board, 0.2)
    const before = BoardEngine.playerPosition(board)
    BoardEngine.pressSpace(board)
    compare(board.mode, "drawing")
    fuzzyCompare(BoardEngine.playerPosition(board).x, before.x, 0.0001)
    BoardEngine.advancePlayer(board, 0, -1, 0.5)
    compare(board.player.x, 1)
    compare(board.trail.length, 1)
    fuzzyCompare(BoardEngine.playerPosition(board).x, 1, 0.0001)
  }

  function test_repress_during_partial_backtrack_unwinds_before_new_direction() {
    const board = drawingBoard()
    BoardEngine.releaseSpace(board)
    BoardEngine.advanceRetraction(board, 0.4)
    const before = BoardEngine.playerPosition(board)
    compare(board.trail.length, 4)
    BoardEngine.pressSpace(board)
    fuzzyCompare(BoardEngine.playerPosition(board).x, before.x, 0.0001)
    BoardEngine.advancePlayer(board, 0, -1, 0.6)
    fuzzyCompare(BoardEngine.playerPosition(board).x, 4, 0.0001)
    compare(board.trail.length, 4)
    BoardEngine.advancePlayer(board, 0, -1, 0.5)
    fuzzyCompare(BoardEngine.playerPosition(board).y, 2.5, 0.0001)
  }

  function test_repeated_release_repress_preserves_position_and_history() {
    const board = drawingBoard()
    BoardEngine.releaseSpace(board)
    BoardEngine.advanceRetraction(board, 0.2)
    BoardEngine.pressSpace(board)
    BoardEngine.advancePlayer(board, 1, 0, 0.1)
    BoardEngine.releaseSpace(board)
    BoardEngine.advanceRetraction(board, 0.1)
    const before = BoardEngine.playerPosition(board)
    const trailLength = board.trail.length
    BoardEngine.pressSpace(board)
    const after = BoardEngine.playerPosition(board)
    fuzzyCompare(after.x, before.x, 0.0001)
    fuzzyCompare(after.y, before.y, 0.0001)
    compare(board.trail.length, trailLength)
  }

  function test_backtrack_does_not_pop_trail_before_edge_completion() {
    const board = drawingBoard()
    BoardEngine.releaseSpace(board)
    BoardEngine.advanceRetraction(board, 0.6)
    compare(board.trail.length, 4)
    BoardEngine.advanceRetraction(board, 0.07)
    compare(board.trail.length, 3)
  }

  function test_direction_change_applies_after_latched_edge() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.advancePlayer(board, 1, 0, 0.6, true)
    BoardEngine.advancePlayer(board, 0, -1, 0.6)
    compare(board.player.x, 1)
    compare(board.player.y, 3)
    fuzzyCompare(BoardEngine.playerPosition(board).y, 2.8, 0.0001)
  }

  function test_closure_occurs_only_when_claimed_edge_commits() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.advancePlayer(board, 1, 0, 1, true)
    BoardEngine.advancePlayer(board, 0, -1, 1)
    BoardEngine.advancePlayer(board, 0, -1, 1)
    const partial = BoardEngine.advancePlayer(board, 0, -1, 0.99)
    verify(!partial.closed)
    compare(board.player.y, 1)
    const committed = BoardEngine.advancePlayer(board, 1, 0, 0.01)
    verify(committed.closed)
    compare(board.player.y, 0)
  }

  function test_full_retraction_restores_origin() {
    const board = drawingBoard()
    BoardEngine.releaseSpace(board)
    BoardEngine.advanceRetraction(board, 8)
    compare(board.mode, "boundary")
    compare(board.player.x, board.origin.x)
    compare(board.player.y, board.origin.y)
    compare(board.trail.length, 0)
  }

  function test_post_fill_boundary_rejects_claimed_interior_but_allows_edge() {
    const board = BoardEngine.createBoard(8, 8, 0, 3)
    for (let y = 1; y < 7; y++) {
      BoardEngine.setCellForTest(board, 1, y, BoardEngine.CLAIMED)
      BoardEngine.setCellForTest(board, 2, y, BoardEngine.CLAIMED)
      BoardEngine.setCellForTest(board, 3, y, BoardEngine.CLAIMED)
    }
    board.player = { x: 3, y: 3 }
    verify(!BoardEngine.stepPlayer(board, -1, 0).moved)
    verify(BoardEngine.stepPlayer(board, 0, 1).moved)
  }

  function filledBoard(width, height) {
    const board = BoardEngine.createBoard(width, height, 0, Math.floor(height / 2))
    for (let y = 1; y < height - 1; y++)
      for (let x = 1; x < width - 1; x++)
        BoardEngine.setCellForTest(board, x, y, BoardEngine.CLAIMED)
    return board
  }

  function test_boundary_move_follows_straight_contour_across_hidden_corner_cell() {
    const board = filledBoard(6, 6)
    BoardEngine.setCellForTest(board, 2, 1, BoardEngine.UNCLAIMED)
    BoardEngine.setCellForTest(board, 3, 2, BoardEngine.UNCLAIMED)
    BoardEngine.setCellForTest(board, 3, 3, BoardEngine.UNCLAIMED)
    board.player = { x: 3, y: 1 }

    const result = BoardEngine.stepPlayer(board, 0, 1, false)

    verify(result.moved)
    compare(board.player.x, 2)
    compare(board.player.y, 3)
  }

  function test_reverse_boundary_move_skips_the_same_hidden_corner_cell() {
    const board = filledBoard(6, 6)
    BoardEngine.setCellForTest(board, 2, 1, BoardEngine.UNCLAIMED)
    BoardEngine.setCellForTest(board, 3, 2, BoardEngine.UNCLAIMED)
    BoardEngine.setCellForTest(board, 3, 3, BoardEngine.UNCLAIMED)
    board.player = { x: 2, y: 3 }

    const result = BoardEngine.stepPlayer(board, 0, -1, false)

    verify(result.moved)
    compare(board.player.x, 3)
    compare(board.player.y, 1)
  }

  function test_boundary_move_rejects_cell_with_opposite_unclaimed_sides() {
    const board = filledBoard(7, 5)
    BoardEngine.setCellForTest(board, 1, 2, BoardEngine.UNCLAIMED)
    BoardEngine.setCellForTest(board, 3, 1, BoardEngine.UNCLAIMED)
    BoardEngine.setCellForTest(board, 3, 3, BoardEngine.UNCLAIMED)
    board.player = { x: 2, y: 2 }

    const result = BoardEngine.stepPlayer(board, 1, 0, false)

    verify(!result.moved)
    compare(board.player.x, 2)
    compare(board.player.y, 2)
  }

  function test_boundary_move_rejects_outer_cell_detached_from_unclaimed_contour() {
    const board = BoardEngine.createBoard(7, 6, 0, 3)
    BoardEngine.setCellForTest(board, 2, 1, BoardEngine.CLAIMED)
    board.player = { x: 1, y: 0 }

    const result = BoardEngine.stepPlayer(board, 1, 0, false)

    verify(!result.moved)
    compare(board.player.x, 1)
    compare(board.player.y, 0)
  }

  function addVerticalTrail(board, x) {
    board.trail = []
    for (let y = 1; y < board.height - 1; y++) {
      BoardEngine.setCellForTest(board, x, y, BoardEngine.TRAIL)
      board.trail.push({ x: x, y: y })
    }
  }

  function test_closure_keeps_smaller_boss_component_and_removes_minor_from_claimed_side() {
    const board = BoardEngine.createBoard(10, 8, 0, 3)
    addVerticalTrail(board, 4)
    const boss = { x: 2, y: 3 }
    const retainedMinor = { x: 2, y: 4 }
    const capturedMinor = { x: 7, y: 4 }
    const minors = [retainedMinor, capturedMinor]

    const result = BoardEngine.resolveClosure(board, boss, minors)

    compare(BoardEngine.cellAt(board, 2, 2), BoardEngine.UNCLAIMED)
    compare(BoardEngine.cellAt(board, 7, 4), BoardEngine.CLAIMED)
    compare(minors.length, 1)
    compare(minors[0], retainedMinor)
    compare(result.removedEnemies.length, 1)
    compare(result.removedEnemies[0], capturedMinor)
    verify(result.newlyClaimed[4 * board.width + 7])
  }

  function test_equal_component_tie_keeps_first_discovered_component() {
    const board = BoardEngine.createBoard(9, 8, 0, 3)
    addVerticalTrail(board, 4)
    const rightEnemy = { x: 6, y: 3 }
    const enemies = [rightEnemy]

    const result = BoardEngine.resolveClosure(board, null, enemies)

    compare(BoardEngine.cellAt(board, 2, 2), BoardEngine.UNCLAIMED)
    compare(BoardEngine.cellAt(board, 6, 2), BoardEngine.CLAIMED)
    compare(enemies.length, 0)
    compare(result.removedEnemies.length, 1)
    compare(result.removedEnemies[0], rightEnemy)
  }

  function test_percentage_excludes_outer_border() {
    const board = BoardEngine.createBoard(6, 6, 0, 2)
    compare(BoardEngine.claimedRatio(board), 0)
    BoardEngine.setCellForTest(board, 1, 1, BoardEngine.CLAIMED)
    fuzzyCompare(BoardEngine.claimedRatio(board), 1 / 16, 0.0001)
  }

  function test_enemy_touching_trail_hits_once() {
    const board = drawingBoard()
    const enemy = BoardEngine.createPrimaryEnemy(4, 3, -1, 0, 1)
    const result = BoardEngine.advanceEnemies(board, [enemy], [], 1, 1, 0)
    verify(result.hit)
    compare(result.reason, "primary-trail")
  }

  function test_primary_and_spark_collide_with_committed_player_cell() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    const enemy = BoardEngine.createPrimaryEnemy(0, 3, 1, 0, 0)
    compare(BoardEngine.advanceEnemies(board, [enemy], [], 0, 1, 0).reason, "primary-player")
    board.boundaryPaths = [[{ x: 0, y: 3 }, { x: 0, y: 2 }]]
    const spark = BoardEngine.createSpark(0, 1, 0)
    compare(BoardEngine.advanceEnemies(board, [], [spark], 0, 1, 0).reason, "spark-player")
  }

  function test_redirect_rate_changes_deterministic_open_space_cadence() {
    const slowBoard = BoardEngine.createBoard(20, 12, 0, 5)
    const fastBoard = BoardEngine.createBoard(20, 12, 0, 5)
    const slow = BoardEngine.createPrimaryEnemy(10, 6, 1, 0, 0)
    const fast = BoardEngine.createPrimaryEnemy(10, 6, 1, 0, 0)
    BoardEngine.advanceEnemies(slowBoard, [slow], [], 4, 1, 0, 0.16)
    BoardEngine.advanceEnemies(fastBoard, [fast], [], 4, 1, 0, 0.30)
    fuzzyCompare(slow.vx, 1, 0.0001)
    verify(Math.abs(fast.vx - 1) > 0.0001 || Math.abs(fast.vy) > 0.0001)
    verify(BoardEngine.cellAt(fastBoard, Math.round(fast.x + fast.vx), Math.round(fast.y + fast.vy)) !== BoardEngine.CLAIMED)
  }

  function test_zero_redirect_rate_does_not_redirect_in_open_space() {
    const board = BoardEngine.createBoard(20, 12, 0, 5)
    const enemy = BoardEngine.createPrimaryEnemy(10, 6, 1, 0, 0)
    BoardEngine.advanceEnemies(board, [enemy], [], 20, 1, 1, 0)
    fuzzyCompare(enemy.vx, 1, 0.0001)
    fuzzyCompare(enemy.vy, 0, 0.0001)
  }

  function test_speed_multiplier_caps_at_one_point_three_five() {
    compare(BoardEngine.speedMultiplier(1, 1, 0.35), 1.35)
    compare(BoardEngine.speedMultiplier(0.5, 1, 0.35), 1.175)
  }
}
