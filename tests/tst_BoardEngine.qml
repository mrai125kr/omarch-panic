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

  function test_create_maps_start_cell_to_exposed_edge_midpoint() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    compare(board.topologyRevision, 1)
    verify(BoardEngine.boundaryStateIsValid(board))
    const segment = board.contour.segments[board.boundary.segmentIndex]
    compare(segment.claimedX, 0)
    compare(segment.claimedY, 3)
    fuzzyCompare(BoardEngine.playerPosition(board).x, 1, 0.000001)
    fuzzyCompare(BoardEngine.playerPosition(board).y, 3.5, 0.000001)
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

  function test_sparks_remain_on_canonical_cycle_after_multiple_laps_both_directions() {
    const board = concaveContourBoard()
    const cycleIndex = 0
    const cycle = board.contour.cycles[cycleIndex]
    verify(cycle.length > 4)
    const cycleSegments = ({})
    for (let index = 0; index < cycle.length; index++)
      cycleSegments[cycle[index]] = true

    for (let directionIndex = 0; directionIndex < 2; directionIndex++) {
      const direction = directionIndex === 0 ? 1 : -1
      const spark = BoardEngine.createSpark(cycleIndex, direction, 3.25)
      for (let sample = 0; sample < cycle.length * 3 + 5; sample++) {
        BoardEngine.advanceEnemies(board, [], [spark], 0.37, 1, 0)
        verify(cycleSegments[spark.segmentIndex] === true)
        verify(spark.offset >= 0 && spark.offset <= 1)
        const segment = board.contour.segments[spark.segmentIndex]
        const x = segment.x1 + segment.dx * spark.offset
        const y = segment.y1 + segment.dy * spark.offset
        const cross = (x - segment.x1) * segment.dy
          - (y - segment.y1) * segment.dx
        fuzzyCompare(cross, 0, 0.000001)
      }
      compare(spark.cycleIndex, cycleIndex)
      compare(spark.direction, direction)
      fuzzyCompare(spark.speed, 3.25, 0.000001)
    }
  }

  function test_rejects_direct_reverse_without_closing() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.advancePlayer(board, 1, 0, 0.5, true)
    BoardEngine.advancePlayer(board, 1, 0, 1, true)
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
    BoardEngine.advancePlayer(board, 1, 0, 0.5, true)
    BoardEngine.advancePlayer(board, 0, -1, 1)
    BoardEngine.advancePlayer(board, 0, -1, 1)

    const result = BoardEngine.advancePlayer(board, 0, -1, 0.5)
    const trail = BoardEngine.trailCells(board)

    compare(result.moved, true)
    compare(result.closed, true)
    compare(result.hit, false)
    compare(result.reason, "closed")
    compare(board.mode, "closing")
    compare(trail.length, 3)
    compare(trail[2].x, 1)
    compare(trail[2].y, 1)
  }

  function test_rejects_non_adjacent_active_trail_crossing() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.advancePlayer(board, 1, 0, 0.5, true)
    BoardEngine.advancePlayer(board, 1, 0, 1, true)
    BoardEngine.advancePlayer(board, 0, -1, 1)
    BoardEngine.advancePlayer(board, -1, 0, 1)

    const trailLength = BoardEngine.trailCells(board).length
    const result = BoardEngine.stepPlayer(board, 0, 1)

    verify(!result.moved)
    compare(board.player.x, 1)
    compare(board.player.y, 2)
    compare(BoardEngine.trailCells(board).length, trailLength)
  }

  function drawingBoard() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.advancePlayer(board, 1, 0, 0.5, true)
    BoardEngine.advancePlayer(board, 1, 0, 1)
    BoardEngine.advancePlayer(board, 1, 0, 1)
    BoardEngine.advancePlayer(board, 1, 0, 1)
    return board
  }

  function boundarySnapshot(board) {
    const segment = board.contour.segments[board.boundary.segmentIndex]
    return {
      segmentIndex: board.boundary.segmentIndex,
      offset: board.boundary.offset,
      edgeKey: segment.key,
      startPort: segment.startPort,
      endPort: segment.endPort
    }
  }

  function verifySamePoint(actual, expected) {
    fuzzyCompare(actual.x, expected.x, 0.000001)
    fuzzyCompare(actual.y, expected.y, 0.000001)
  }

  function test_cancel_active_draw_clears_trail_and_restores_exact_contour_origin() {
    const board = BoardEngine.createBoard(8, 8, 0, 3)
    BoardEngine.setBoundaryPositionForTest(board, board.boundary.segmentIndex, 0.2)
    const origin = boundarySnapshot(board)
    const originPosition = BoardEngine.playerPosition(board)
    const segment = board.contour.segments[origin.segmentIndex]
    const dx = segment.unclaimedX - segment.claimedX
    const dy = segment.unclaimedY - segment.claimedY
    BoardEngine.advancePlayer(board, dx, dy, 2, true)
    const activeTrail = BoardEngine.trailCells(board)
    verify(activeTrail.length > 0)

    verify(typeof BoardEngine.cancelActiveDraw === "function")
    if (typeof BoardEngine.cancelActiveDraw !== "function") return
    verify(BoardEngine.cancelActiveDraw(board))

    compare(board.mode, "boundary")
    compare(board.trail.length, 0)
    compare(board.motion, null)
    compare(board.connector, null)
    compare(board.boundary.segmentIndex, origin.segmentIndex)
    fuzzyCompare(board.boundary.offset, origin.offset, 0.000001)
    verifySamePoint(BoardEngine.playerPosition(board), originPosition)
    for (let index = 0; index < activeTrail.length; index++)
      compare(BoardEngine.cellAt(board, activeTrail[index].x, activeTrail[index].y),
        BoardEngine.UNCLAIMED)
  }

  function test_cancel_active_draw_is_no_op_on_boundary() {
    const board = BoardEngine.createBoard(8, 8, 0, 3)
    BoardEngine.setBoundaryPositionForTest(board, board.boundary.segmentIndex, 0.2)
    const boundary = board.boundary
    const before = BoardEngine.playerPosition(board)

    verify(typeof BoardEngine.cancelActiveDraw === "function")
    if (typeof BoardEngine.cancelActiveDraw !== "function") return
    verify(!BoardEngine.cancelActiveDraw(board))

    verify(board.boundary === boundary)
    verifySamePoint(BoardEngine.playerPosition(board), before)
    compare(board.mode, "boundary")
  }

  function test_start_connector_release_repress_and_retraction_matrix() {
    const progressValues = [0, 0.0001, 0.5, 0.9999, 1]
    for (let index = 0; index < progressValues.length; index++) {
      const progress = progressValues[index]
      const board = BoardEngine.createBoard(8, 8, 0, 3)
      const origin = boundarySnapshot(board)

      BoardEngine.advancePlayer(board, 1, 0, progress * 0.5, true)
      const releasedAt = BoardEngine.playerPosition(board)
      compare(board.mode, "drawing")
      verify(board.connector !== null)
      compare(board.trail.length, progress === 1 ? 1 : 0)

      BoardEngine.releaseSpace(board)
      const reverseDistance = Math.min(progress * 0.5, 0.1 * 1.5)
      BoardEngine.advanceRetraction(board, 0.1)
      const reversedAt = BoardEngine.playerPosition(board)
      fuzzyCompare(releasedAt.x - reversedAt.x, reverseDistance, 0.000001)
      fuzzyCompare(releasedAt.y, reversedAt.y, 0.000001)

      BoardEngine.pressSpace(board)
      verifySamePoint(BoardEngine.playerPosition(board), reversedAt)
      BoardEngine.releaseSpace(board)
      BoardEngine.advanceRetraction(board, 10)
      compare(board.mode, "boundary")
      compare(board.trail.length, 0)
      compare(board.boundary.segmentIndex, origin.segmentIndex)
      fuzzyCompare(board.boundary.offset, origin.offset, 0.000001)
      const restored = board.contour.segments[board.boundary.segmentIndex]
      compare(restored.key, origin.edgeKey)
      compare(restored.startPort, origin.startPort)
      compare(restored.endPort, origin.endPort)
    }
  }

  function test_start_alignment_finishes_at_midpoint_and_restores_exact_port() {
    const board = BoardEngine.createBoard(8, 8, 0, 3)
    BoardEngine.setBoundaryPositionForTest(board, board.boundary.segmentIndex, 0.2)
    const origin = boundarySnapshot(board)
    const segment = board.contour.segments[origin.segmentIndex]
    const direction = {
      x: segment.unclaimedX - segment.claimedX,
      y: segment.unclaimedY - segment.claimedY
    }

    BoardEngine.advancePlayer(board, direction.x, direction.y, 0.3, true)
    compare(board.motion.kind, "start-connector")
    verifySamePoint(BoardEngine.playerPosition(board), board.connector.start.from)
    BoardEngine.advancePlayer(board, direction.x, direction.y, 0.5, true)
    compare(board.trail.length, 1)

    BoardEngine.releaseSpace(board)
    BoardEngine.advanceRetraction(board, 10)
    compare(board.boundary.segmentIndex, origin.segmentIndex)
    fuzzyCompare(board.boundary.offset, 0.2, 0.000001)
    compare(board.originBoundary.edgeKey, origin.edgeKey)
    compare(board.originBoundary.portFrom, origin.startPort)
    compare(board.originBoundary.portTo, origin.endPort)
  }

  function test_trail_motion_release_repress_matrix_has_no_duplicates() {
    const progressValues = [0, 0.0001, 0.5, 0.9999, 1]
    for (let index = 0; index < progressValues.length; index++) {
      const progress = progressValues[index]
      const board = BoardEngine.createBoard(8, 8, 0, 3)
      BoardEngine.advancePlayer(board, 1, 0, 0.5, true)
      BoardEngine.advancePlayer(board, 1, 0, progress, true)
      const before = BoardEngine.playerPosition(board)
      const beforeTrail = BoardEngine.trailCells(board)

      BoardEngine.releaseSpace(board)
      BoardEngine.advanceRetraction(board, 0.1)
      const reversed = BoardEngine.playerPosition(board)
      const expectedReverse = 0.15
      fuzzyCompare(before.x - reversed.x, expectedReverse, 0.000001)
      BoardEngine.pressSpace(board)
      verifySamePoint(BoardEngine.playerPosition(board), reversed)
      BoardEngine.advancePlayer(board, 1, 0, expectedReverse)
      verifySamePoint(BoardEngine.playerPosition(board), before)
      compare(BoardEngine.trailCells(board).length, beforeTrail.length)
      const seen = ({})
      for (let trailIndex = 0; trailIndex < board.trail.length; trailIndex++) {
        const key = board.trail[trailIndex].x + "," + board.trail[trailIndex].y
        verify(!seen[key])
        seen[key] = true
      }
    }
  }

  function finalConnectorBoard(progress) {
    const board = BoardEngine.createBoard(8, 8, 0, 3)
    BoardEngine.advancePlayer(board, 1, 0, 0.5, true)
    for (let step = 0; step < 5; step++)
      BoardEngine.advancePlayer(board, 1, 0, 1, true)
    BoardEngine.advancePlayer(board, 1, 0, progress * 0.5, true)
    return board
  }

  function test_final_connector_release_repress_and_retraction_matrix() {
    const progressValues = [0, 0.0001, 0.5, 0.9999, 1]
    for (let index = 0; index < progressValues.length; index++) {
      const progress = progressValues[index]
      const board = finalConnectorBoard(progress)
      const before = BoardEngine.playerPosition(board)
      compare(board.connector.final.kind, "final")

      BoardEngine.releaseSpace(board)
      BoardEngine.advanceRetraction(board, 0.1)
      const reversed = BoardEngine.playerPosition(board)
      const expectedReverse = 0.15
      fuzzyCompare(before.x - reversed.x, expectedReverse, 0.000001)
      BoardEngine.pressSpace(board)
      verifySamePoint(BoardEngine.playerPosition(board), reversed)
      const resumed = BoardEngine.advancePlayer(board, 1, 0, expectedReverse)
      compare(resumed.closed, progress === 1)
      verifySamePoint(BoardEngine.playerPosition(board), before)
      const seen = ({})
      for (let trailIndex = 0; trailIndex < board.trail.length; trailIndex++) {
        const key = board.trail[trailIndex].x + "," + board.trail[trailIndex].y
        verify(!seen[key])
        seen[key] = true
      }

      BoardEngine.releaseSpace(board)
      BoardEngine.advanceRetraction(board, 20)
      compare(board.mode, "boundary")
      compare(board.boundary.segmentIndex, board.originBoundary.segmentIndex)
      fuzzyCompare(board.boundary.offset, board.originBoundary.offset, 0.000001)
      const restored = board.contour.segments[board.boundary.segmentIndex]
      compare(restored.key, board.originBoundary.edgeKey)
      compare(restored.startPort, board.originBoundary.portFrom)
      compare(restored.endPort, board.originBoundary.portTo)
    }
  }

  function segmentWithInwardDirection(board, dx, dy) {
    for (let index = 0; index < board.contour.segments.length; index++) {
      const segment = board.contour.segments[index]
      const centered = dx !== 0 ? segment.unclaimedY === 3
                                : segment.unclaimedX === 3
      if (centered && segment.unclaimedX - segment.claimedX === dx
          && segment.unclaimedY - segment.claimedY === dy)
        return index
    }
    return -1
  }

  function test_closure_rebinds_on_rebuilt_contour_from_all_directions() {
    const directions = [
      { x: 1, y: 0 }, { x: -1, y: 0 },
      { x: 0, y: 1 }, { x: 0, y: -1 }
    ]
    for (let directionIndex = 0; directionIndex < directions.length;
         directionIndex++) {
      const direction = directions[directionIndex]
      for (let retainedSide = -1; retainedSide <= 1; retainedSide += 2) {
        const board = BoardEngine.createBoard(8, 8, 0, 3)
        const segmentIndex = segmentWithInwardDirection(board,
          direction.x, direction.y)
        verify(segmentIndex >= 0)
        BoardEngine.setBoundaryPositionForTest(board, segmentIndex, 0.5)
        const beforeRatio = BoardEngine.claimedRatio(board)
        const beforeRevision = board.topologyRevision
        const closure = BoardEngine.advancePlayer(board, direction.x,
          direction.y, 20, true)
        verify(closure.closed)

        const final = board.connector.final
        const boss = direction.x !== 0
          ? { x: 3, y: retainedSide < 0 ? 1 : 6 }
          : { x: retainedSide < 0 ? 1 : 6, y: 3 }
        const result = BoardEngine.resolveClosure(board, boss, [])

        verify(result.ratio > beforeRatio)
        compare(board.topologyRevision, beforeRevision + 1)
        verify(BoardEngine.boundaryStateIsValid(board))
        verify(BoardEngine.pointIsOnContour(board,
          BoardEngine.playerPosition(board)))
        const rebound = board.contour.segments[board.boundary.segmentIndex]
        compare(board.boundary.offset, 0.5)
        if (direction.x !== 0)
          verify((rebound.unclaimedY - final.unclaimedY) * retainedSide > 0)
        else
          verify((rebound.unclaimedX - final.unclaimedX) * retainedSide > 0)
      }
    }
  }

  function test_active_trail_segments_include_connectors_and_fractional_motion() {
    const board = BoardEngine.createBoard(8, 8, 0, 3)
    BoardEngine.advancePlayer(board, 1, 0, 0.25, true)
    let segments = BoardEngine.activeTrailSegments(board)
    compare(segments.length, 1)
    fuzzyCompare(segments[0].x2 - segments[0].x1, 0.25, 0.000001)

    BoardEngine.advancePlayer(board, 1, 0, 0.75, true)
    segments = BoardEngine.activeTrailSegments(board)
    compare(segments.length, 2)
    fuzzyCompare(segments[0].x2 - segments[0].x1, 0.5, 0.000001)
    fuzzyCompare(segments[1].x2 - segments[1].x1, 0.5, 0.000001)
  }

  function test_long_trail_contact_geometry_stays_bounded() {
    const board = BoardEngine.createBoard(120, 68, 0, 34)
    BoardEngine.advancePlayer(board, 1, 0, 80.5, true)
    verify(board.trail.length > 70)
    verify(BoardEngine.activeTrailSegments(board).length > 70)

    let contactSegments = BoardEngine.activeTrailContactSegments(board)
    compare(contactSegments.length, 1)

    BoardEngine.advancePlayer(board, 0, -1, 0.25, true)
    contactSegments = BoardEngine.activeTrailContactSegments(board)
    compare(contactSegments.length, 2)
    const position = BoardEngine.playerPosition(board)
    fuzzyCompare(contactSegments[1].x2, position.x, 0.000001)
    fuzzyCompare(contactSegments[1].y2, position.y, 0.000001)
  }

  function test_long_straight_render_geometry_allocates_per_turn_not_cell() {
    const board = BoardEngine.createBoard(120, 68, 0, 34)
    BoardEngine.advancePlayer(board, 1, 0, 80, true)
    verify(board.trail.length > 70)

    let segments = BoardEngine.compressedActiveTrailSegments(board,
      BoardEngine.playerPosition(board))
    compare(segments.length, 1)

    BoardEngine.advancePlayer(board, 0, -1, 12, true)
    segments = BoardEngine.compressedActiveTrailSegments(board,
      BoardEngine.playerPosition(board))
    compare(segments.length, 2)
  }

  function test_partial_first_edge_release_reverses_continuously_at_one_point_five() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.advancePlayer(board, 1, 0, 0.4, true)
    fuzzyCompare(BoardEngine.playerPosition(board).x, 1.4, 0.0001)
    fuzzyCompare(BoardEngine.playerPosition(board).y, 3.5, 0.0001)

    BoardEngine.releaseSpace(board)
    compare(board.mode, "retracting")
    BoardEngine.advanceRetraction(board, 0.2)
    fuzzyCompare(BoardEngine.playerPosition(board).x, 1.1, 0.0001)
    fuzzyCompare(BoardEngine.playerPosition(board).y, 3.5, 0.0001)
    compare(board.trail.length, 0)
  }

  function test_repress_during_partial_draw_has_no_jump_and_resumes_same_edge() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.advancePlayer(board, 1, 0, 0.5, true)
    BoardEngine.advancePlayer(board, 1, 0, 0.8, true)
    BoardEngine.releaseSpace(board)
    BoardEngine.advanceRetraction(board, 0.2)
    const before = BoardEngine.playerPosition(board)
    BoardEngine.pressSpace(board)
    compare(board.mode, "drawing")
    fuzzyCompare(BoardEngine.playerPosition(board).x, before.x, 0.0001)
    BoardEngine.advancePlayer(board, 0, -1, 0.5)
    compare(board.player.x, 2)
    compare(board.trail.length, 2)
    fuzzyCompare(BoardEngine.playerPosition(board).x, 2.5, 0.0001)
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
    fuzzyCompare(BoardEngine.playerPosition(board).x, 4.5, 0.0001)
    compare(board.trail.length, 4)
    BoardEngine.advancePlayer(board, 0, -1, 0.5)
    fuzzyCompare(BoardEngine.playerPosition(board).y, 3, 0.0001)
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
    BoardEngine.advancePlayer(board, 1, 0, 0.5, true)
    BoardEngine.advancePlayer(board, 1, 0, 0.6, true)
    BoardEngine.advancePlayer(board, 0, -1, 0.6)
    compare(board.player.x, 2)
    compare(board.player.y, 3)
    fuzzyCompare(BoardEngine.playerPosition(board).y, 3.3, 0.0001)
  }

  function test_closure_occurs_only_when_claimed_edge_commits() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.advancePlayer(board, 1, 0, 0.5, true)
    BoardEngine.advancePlayer(board, 0, -1, 1)
    BoardEngine.advancePlayer(board, 0, -1, 1)
    const partial = BoardEngine.advancePlayer(board, 0, -1, 0.49)
    verify(!partial.closed)
    compare(board.player.y, 1)
    const committed = BoardEngine.advancePlayer(board, 1, 0, 0.01)
    verify(committed.closed)
    compare(board.player.y, 1)
    verifySamePoint(BoardEngine.playerPosition(board), board.connector.final.to)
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

  function test_space_draw_at_created_corner_uses_adjacent_contour_face() {
    const board = concaveContourBoard()
    let cornerSegment = -1
    let drawDirection = null

    for (let index = 0; index < board.contour.segments.length; index++) {
      const segment = board.contour.segments[index]
      const successor = board.contour.segments[segment.successor]
      const currentInward = {
        x: segment.unclaimedX - segment.claimedX,
        y: segment.unclaimedY - segment.claimedY
      }
      const successorInward = {
        x: successor.unclaimedX - successor.claimedX,
        y: successor.unclaimedY - successor.claimedY
      }
      if (successorInward.x !== currentInward.x
          || successorInward.y !== currentInward.y) {
        if (successorInward.x === -segment.dx
            && successorInward.y === -segment.dy) continue
        cornerSegment = index
        drawDirection = successorInward
        break
      }
    }

    verify(cornerSegment >= 0)
    BoardEngine.setBoundaryPositionForTest(board, cornerSegment, 1)
    const corner = BoardEngine.playerPosition(board)
    const result = BoardEngine.advancePlayer(board, drawDirection.x,
      drawDirection.y, 0.1, true)

    verify(result.moved)
    compare(board.mode, "drawing")
    fuzzyCompare(board.origin.x, corner.x, 0.000001)
    fuzzyCompare(board.origin.y, corner.y, 0.000001)
    compare(board.originBoundary.segmentIndex,
      board.contour.segments[cornerSegment].successor)
    fuzzyCompare(board.originBoundary.offset, 0, 0.000001)
  }

  function filledBoard(width, height) {
    const board = BoardEngine.createBoard(width, height, 0, Math.floor(height / 2))
    for (let y = 1; y < height - 1; y++)
      for (let x = 1; x < width - 1; x++)
        BoardEngine.setCellForTest(board, x, y, BoardEngine.CLAIMED)
    return board
  }

  function concaveContourBoard() {
    const board = filledBoard(7, 7)
    const unclaimed = [
      [2, 2], [3, 2], [4, 2],
      [2, 3],
      [2, 4], [3, 4]
    ]
    for (let index = 0; index < unclaimed.length; index++)
      BoardEngine.setCellForTest(board, unclaimed[index][0], unclaimed[index][1],
        BoardEngine.UNCLAIMED)
    BoardEngine.rebuildContour(board)
    return board
  }

  function checkerboardContourBoard() {
    const board = filledBoard(6, 6)
    BoardEngine.setCellForTest(board, 2, 2, BoardEngine.UNCLAIMED)
    BoardEngine.setCellForTest(board, 3, 3, BoardEngine.UNCLAIMED)
    BoardEngine.rebuildContour(board)
    return board
  }

  function assertPositionOnCanonicalContour(board) {
    const point = BoardEngine.playerPosition(board)
    verify(BoardEngine.pointIsOnContour(board, point))
    verify(BoardEngine.boundaryStateIsValid(board))
  }

  function assertEverySegmentMovesBothWays(board) {
    const offsets = [0, 0.25, 0.5, 0.75, 1]
    for (let segmentIndex = 0; segmentIndex < board.contour.segments.length;
         segmentIndex++) {
      const segment = board.contour.segments[segmentIndex]
      for (let offsetIndex = 0; offsetIndex < offsets.length; offsetIndex++) {
        const offset = offsets[offsetIndex]
        BoardEngine.setBoundaryPositionForTest(board, segmentIndex, offset)
        const before = BoardEngine.playerPosition(board)
        const forward = BoardEngine.advancePlayer(board, segment.dx, segment.dy,
          0.125, false)
        assertPositionOnCanonicalContour(board)
        const successor = board.contour.segments[segment.successor]
        const successorContinues = successor.dx === segment.dx
          && successor.dy === segment.dy
        if (offset < 1) {
          verify(forward.moved)
          compare(board.boundary.segmentIndex, segmentIndex)
          fuzzyCompare(board.boundary.offset, offset + 0.125, 0.000001)
        } else if (successorContinues) {
          verify(forward.moved)
          compare(board.boundary.segmentIndex, segment.successor)
          fuzzyCompare(board.boundary.offset, 0.125, 0.000001)
        } else {
          verify(!forward.moved)
          compare(forward.reason, "direction-blocked")
          compare(board.boundary.segmentIndex, segmentIndex)
          fuzzyCompare(board.boundary.offset, 1, 0.000001)
          fuzzyCompare(BoardEngine.playerPosition(board).x, before.x, 0.000001)
          fuzzyCompare(BoardEngine.playerPosition(board).y, before.y, 0.000001)
        }

        BoardEngine.setBoundaryPositionForTest(board, segmentIndex, offset)
        const reverseBefore = BoardEngine.playerPosition(board)
        const reverse = BoardEngine.advancePlayer(board, -segment.dx, -segment.dy,
          0.125, false)
        assertPositionOnCanonicalContour(board)
        const predecessor = board.contour.segments[segment.predecessor]
        const predecessorContinues = predecessor.dx === segment.dx
          && predecessor.dy === segment.dy
        if (offset > 0) {
          verify(reverse.moved)
          compare(board.boundary.segmentIndex, segmentIndex)
          fuzzyCompare(board.boundary.offset, offset - 0.125, 0.000001)
        } else if (predecessorContinues) {
          verify(reverse.moved)
          compare(board.boundary.segmentIndex, segment.predecessor)
          fuzzyCompare(board.boundary.offset, 0.875, 0.000001)
        } else {
          verify(!reverse.moved)
          compare(reverse.reason, "direction-blocked")
          compare(board.boundary.segmentIndex, segmentIndex)
          fuzzyCompare(board.boundary.offset, 0, 0.000001)
          fuzzyCompare(BoardEngine.playerPosition(board).x, reverseBefore.x, 0.000001)
          fuzzyCompare(BoardEngine.playerPosition(board).y, reverseBefore.y, 0.000001)
        }
      }
    }
  }

  function test_concave_and_checkerboard_segments_move_exactly_both_ways() {
    assertEverySegmentMovesBothWays(concaveContourBoard())
    assertEverySegmentMovesBothWays(checkerboardContourBoard())
  }

  function test_checkerboard_walk_stays_on_original_cycle() {
    const board = checkerboardContourBoard()
    const checkerboardVertex = "3,3"
    const ports = board.contour.portsByVertex[checkerboardVertex]
    compare(ports.length, 2)
    let startSegment = -1
    for (let index = 0; index < board.contour.segments.length; index++) {
      const segment = board.contour.segments[index]
      if (segment.x2 === 3 && segment.y2 === 3) {
        startSegment = index
        break
      }
    }
    verify(startSegment >= 0)
    BoardEngine.setBoundaryPositionForTest(board, startSegment, 0.5)
    const originalCycle = BoardEngine.boundaryCycleIndex(board)
    verify(originalCycle >= 0)
    const cycleLength = board.contour.cycles[originalCycle].length

    for (let step = 0; step < cycleLength; step++) {
      const segment = board.contour.segments[board.boundary.segmentIndex]
      BoardEngine.advancePlayer(board, segment.dx, segment.dy,
        1 - board.boundary.offset, false)
      compare(BoardEngine.boundaryCycleIndex(board), originalCycle)
      assertPositionOnCanonicalContour(board)
      const successor = board.contour.segments[segment.successor]
      const result = BoardEngine.advancePlayer(board, successor.dx, successor.dy,
        0.25, false)
      verify(result.moved)
      compare(board.boundary.segmentIndex, segment.successor)
      compare(BoardEngine.boundaryCycleIndex(board), originalCycle)
      assertPositionOnCanonicalContour(board)
    }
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

  function test_primary_and_spark_collide_with_geometric_player_position() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    BoardEngine.advancePlayer(board, 1, 0, 1, true)
    BoardEngine.setCellForTest(board, 1, 3, BoardEngine.UNCLAIMED)
    const playerPoint = BoardEngine.playerPosition(board)
    const enemy = BoardEngine.createPrimaryEnemy(playerPoint.x, playerPoint.y, 1, 0, 0)
    compare(BoardEngine.advanceEnemies(board, [enemy], [], 0, 1, 0).reason, "primary-player")

    const sparkBoard = BoardEngine.createBoard(12, 8, 0, 3)
    const cycleIndex = BoardEngine.boundaryCycleIndex(sparkBoard)
    const spark = BoardEngine.createSpark(cycleIndex, 1, 0)
    spark.segmentIndex = sparkBoard.boundary.segmentIndex
    spark.offset = sparkBoard.boundary.offset
    compare(BoardEngine.advanceEnemies(sparkBoard, [], [spark], 0, 1, 0).reason,
      "spark-player")
  }

  function test_primary_near_exact_boundary_player_hits_across_rounding_boundary() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    const enemy = BoardEngine.createPrimaryEnemy(1.01, 3.51, 1, 0, 0)

    const result = BoardEngine.advanceEnemies(board, [enemy], [], 0, 1, 0)

    verify(result.hit)
    compare(result.reason, "primary-player")
  }

  function test_primary_far_from_exact_boundary_player_does_not_hit_in_same_cell() {
    const board = BoardEngine.createBoard(12, 8, 0, 3)
    const enemy = BoardEngine.createPrimaryEnemy(1.49, 4.49, 1, 0, 0)

    const result = BoardEngine.advanceEnemies(board, [enemy], [], 0, 1, 0)

    verify(!result.hit)
    compare(result.reason, "")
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
