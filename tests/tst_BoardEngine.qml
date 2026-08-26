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
    verify(BoardEngine.stepPlayer(board, 1, 0).moved)
    compare(BoardEngine.cellAt(board, 1, 2), BoardEngine.TRAIL)
    compare(board.mode, "drawing")
  }

  function test_rejects_direct_reverse_without_closing() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.stepPlayer(board, 1, 0)
    BoardEngine.stepPlayer(board, 1, 0)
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
    BoardEngine.stepPlayer(board, 1, 0)
    BoardEngine.stepPlayer(board, 0, -1)
    BoardEngine.stepPlayer(board, 0, -1)

    const result = BoardEngine.stepPlayer(board, 0, -1)
    const trail = BoardEngine.trailCells(board)

    compare(result.moved, true)
    compare(result.closed, true)
    compare(result.hit, false)
    compare(result.reason, "closed")
    compare(trail.length, 3)
    compare(trail[2].x, 1)
    compare(trail[2].y, 1)
  }

  function test_rejects_non_adjacent_active_trail_crossing() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.stepPlayer(board, 1, 0)
    BoardEngine.stepPlayer(board, 1, 0)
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
    BoardEngine.stepPlayer(board, 1, 0)
    BoardEngine.stepPlayer(board, 1, 0)
    BoardEngine.stepPlayer(board, 1, 0)
    BoardEngine.stepPlayer(board, 1, 0)
    return board
  }

  function test_release_retracts_at_one_point_five() {
    const board = drawingBoard()
    BoardEngine.releaseSpace(board)
    compare(board.mode, "retracting")
    BoardEngine.advanceRetraction(board, 1)
    compare(board.trail.length, 3)
    compare(board.retractProgress, 0.5)
    BoardEngine.advanceRetraction(board, 1)
    compare(board.trail.length, 1)
    compare(board.retractProgress, 0)
  }

  function test_press_during_retraction_resumes_from_current_cell() {
    const board = drawingBoard()
    BoardEngine.releaseSpace(board)
    BoardEngine.advanceRetraction(board, 1)
    BoardEngine.pressSpace(board)
    compare(board.mode, "drawing")
    compare(board.player.x, 3)
    verify(BoardEngine.stepPlayer(board, 0, -1).moved)
    compare(board.trail.length, 4)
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

  function addVerticalTrail(board, x) {
    board.trail = []
    for (let y = 1; y < board.height - 1; y++) {
      BoardEngine.setCellForTest(board, x, y, BoardEngine.TRAIL)
      board.trail.push({ x: x, y: y })
    }
  }

  function test_closure_keeps_largest_component_and_removes_captured_enemy_in_place() {
    const board = BoardEngine.createBoard(10, 8, 0, 3)
    addVerticalTrail(board, 4)
    const capturedEnemy = { x: 2, y: 3 }
    const retainedEnemy = { x: 7, y: 4 }
    const enemies = [capturedEnemy, retainedEnemy]

    const result = BoardEngine.resolveClosure(board, enemies)

    compare(BoardEngine.cellAt(board, 2, 2), BoardEngine.CLAIMED)
    compare(BoardEngine.cellAt(board, 7, 4), BoardEngine.UNCLAIMED)
    compare(enemies.length, 1)
    compare(enemies[0], retainedEnemy)
    compare(result.removedEnemies.length, 1)
    compare(result.removedEnemies[0], capturedEnemy)
  }

  function test_equal_component_tie_keeps_first_discovered_component() {
    const board = BoardEngine.createBoard(9, 8, 0, 3)
    addVerticalTrail(board, 4)
    const rightEnemy = { x: 6, y: 3 }
    const enemies = [rightEnemy]

    const result = BoardEngine.resolveClosure(board, enemies)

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

  function test_speed_multiplier_caps_at_one_point_three_five() {
    compare(BoardEngine.speedMultiplier(1, 1, 0.35), 1.35)
    compare(BoardEngine.speedMultiplier(0.5, 1, 0.35), 1.175)
  }
}
