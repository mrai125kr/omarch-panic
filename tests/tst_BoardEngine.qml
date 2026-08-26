import QtQuick
import QtTest
import "../src/BoardEngine.js" as BoardEngine

TestCase {
  name: "BoardEngine"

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

  function test_no_self_cross_or_direct_reverse() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.pressSpace(board)
    BoardEngine.stepPlayer(board, 1, 0)
    BoardEngine.stepPlayer(board, 1, 0)
    verify(!BoardEngine.stepPlayer(board, -1, 0).moved)
    verify(!BoardEngine.stepPlayer(board, 0, 1).closed)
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
}
