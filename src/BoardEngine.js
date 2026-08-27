.pragma library
.import "ContourEngine.js" as ContourEngine

var UNCLAIMED = 0
var CLAIMED = 1
var TRAIL = 2

function isFiniteInteger(value) {
  return typeof value === "number" && isFinite(value) && Math.floor(value) === value
}

function createBoard(width, height, startX, startY) {
  if (!isFiniteInteger(width) || !isFiniteInteger(height))
    throw new Error("board dimensions must be finite integers")
  if (width < 4 || height < 4) throw new Error("board must be at least 4x4")
  if (!isFiniteInteger(startX) || !isFiniteInteger(startY) ||
      startX < 0 || startY < 0 || startX >= width || startY >= height ||
      (startX !== 0 && startY !== 0 && startX !== width - 1 && startY !== height - 1))
    throw new Error("start must be on claimed border")
  var cells = new Array(width * height).fill(UNCLAIMED)
  var board = {
    width: width, height: height, cells: cells,
    player: { x: startX, y: startY },
    start: { x: startX, y: startY },
    origin: { x: startX, y: startY },
    mode: "boundary", trail: [], motion: null,
    originBoundary: null, connector: null,
    lastDirection: { x: 0, y: 0 }, claimedInterior: 0,
    directionSeed: 1, contour: null,
    boundary: { segmentIndex: -1, offset: 0.5 }, topologyRevision: 0,
    trailRevision: 0
  }
  for (var x = 0; x < width; x++) { setCell(board, x, 0, CLAIMED); setCell(board, x, height - 1, CLAIMED) }
  for (var y = 0; y < height; y++) { setCell(board, 0, y, CLAIMED); setCell(board, width - 1, y, CLAIMED) }
  rebuildContour(board)
  return board
}

function indexOf(board, x, y) { return y * board.width + x }
function inBounds(board, x, y) { return x >= 0 && y >= 0 && x < board.width && y < board.height }
function cellAt(board, x, y) { return inBounds(board, x, y) ? board.cells[indexOf(board, x, y)] : CLAIMED }
function setCell(board, x, y, value) { board.cells[indexOf(board, x, y)] = value }
function setCellForTest(board, x, y, value) { setCell(board, x, y, value) }
function trailCells(board) { return board.trail.map(function(point) { return { x: point.x, y: point.y } }) }
function bumpTrailRevision(board) {
  board.trailRevision = (Number(board.trailRevision) || 0) + 1
}

function movementResult(moved, closed, reason) {
  return { moved: moved, closed: closed, hit: false, reason: reason }
}

function clamp01(value) { return Math.max(0, Math.min(1, value)) }

function cellCenter(point) { return { x: point.x + 0.5, y: point.y + 0.5 } }

function pointDistance(first, second) {
  var dx = second.x - first.x
  var dy = second.y - first.y
  return Math.sqrt(dx * dx + dy * dy)
}

function playerPosition(board) {
  if (board.mode === "boundary" && boundaryStateIsValid(board))
    return ContourEngine.position(board.contour, board.boundary.segmentIndex,
                                  board.boundary.offset)
  if (!board.motion) return cellCenter(board.player)
  var t = clamp01(board.motion.t)
  return {
    x: board.motion.from.x + (board.motion.to.x - board.motion.from.x) * t,
    y: board.motion.from.y + (board.motion.to.y - board.motion.from.y) * t
  }
}

function startSideMatches(board, segment) {
  var start = board.start
  if (start.x === 0 && segment.x1 === 1 && segment.x2 === 1) return true
  if (start.x === board.width - 1 && segment.x1 === board.width - 1
      && segment.x2 === board.width - 1) return true
  if (start.y === 0 && segment.y1 === 1 && segment.y2 === 1) return true
  if (start.y === board.height - 1 && segment.y1 === board.height - 1
      && segment.y2 === board.height - 1) return true
  return false
}

function syncBoundaryPlayer(board) {
  var point = ContourEngine.position(board.contour, board.boundary.segmentIndex,
                                     board.boundary.offset)
  board.player = { x: point.x, y: point.y }
}

function rebuildContour(board) {
  board.contour = ContourEngine.build(board.width, board.height, board.cells,
                                      CLAIMED, UNCLAIMED)
  board.topologyRevision = (Number(board.topologyRevision) || 0) + 1
  var bestIndex = -1
  var bestDistance = Infinity
  var bestClaimsStart = false
  for (var index = 0; index < board.contour.segments.length; index++) {
    var segment = board.contour.segments[index]
    if (!startSideMatches(board, segment)) continue
    var midpointX = (segment.x1 + segment.x2) * 0.5
    var midpointY = (segment.y1 + segment.y2) * 0.5
    var deltaX = midpointX - board.start.x
    var deltaY = midpointY - board.start.y
    var distance = deltaX * deltaX + deltaY * deltaY
    var claimsStart = segment.claimedX === board.start.x
                   && segment.claimedY === board.start.y
    if ((claimsStart && !bestClaimsStart)
        || (claimsStart === bestClaimsStart && distance < bestDistance)) {
      bestDistance = distance
      bestIndex = index
      bestClaimsStart = claimsStart
    }
  }
  board.boundary = { segmentIndex: bestIndex, offset: 0.5 }
  if (bestIndex >= 0) syncBoundaryPlayer(board)
  return board.contour
}

function setBoundaryPositionForTest(board, segmentIndex, offset) {
  if (!board.contour || segmentIndex < 0
      || segmentIndex >= board.contour.segments.length)
    throw new Error("boundary segment index is out of range")
  board.boundary = { segmentIndex: segmentIndex, offset: clamp01(offset) }
  board.mode = "boundary"
  board.motion = null
  syncBoundaryPlayer(board)
}

function boundaryStateIsValid(board) {
  if (!board || !board.contour || !board.contour.segments || !board.boundary)
    return false
  var segmentIndex = board.boundary.segmentIndex
  var offset = board.boundary.offset
  return isFiniteInteger(segmentIndex) && segmentIndex >= 0
      && segmentIndex < board.contour.segments.length
      && typeof offset === "number" && isFinite(offset)
      && offset >= 0 && offset <= 1
}

function pointIsOnContour(board, point) {
  if (!board || !board.contour || !point) return false
  for (var index = 0; index < board.contour.segments.length; index++)
    if (ContourEngine.containsPoint(board.contour.segments[index], point))
      return true
  return false
}

function boundaryCycleIndex(board) {
  if (!boundaryStateIsValid(board)) return -1
  for (var cycleIndex = 0; cycleIndex < board.contour.cycles.length;
       cycleIndex++)
    if (board.contour.cycles[cycleIndex].indexOf(board.boundary.segmentIndex) >= 0)
      return cycleIndex
  return -1
}

function sameDirection(dx, dy, segment, direction) {
  return direction > 0
    ? dx === segment.dx && dy === segment.dy
    : dx === -segment.dx && dy === -segment.dy
}

function startBoundaryDraw(board, dx, dy, allowAdjacentDraw) {
  var epsilon = 0.000001
  var segmentIndex = board.boundary.segmentIndex
  var segment = board.contour.segments[segmentIndex]
  var inwardX = segment.unclaimedX - segment.claimedX
  var inwardY = segment.unclaimedY - segment.claimedY
  if (dx !== inwardX || dy !== inwardY) {
    if (!allowAdjacentDraw) return false
    if (board.boundary.offset <= epsilon
        && sameDirection(dx, dy, segment, 1)) return false
    if (board.boundary.offset >= 1 - epsilon
        && sameDirection(dx, dy, segment, -1)) return false
    var adjacentIndex = -1
    var adjacentOffset = 0
    if (board.boundary.offset <= epsilon) {
      adjacentIndex = segment.predecessor
      adjacentOffset = 1
    } else if (board.boundary.offset >= 1 - epsilon) {
      adjacentIndex = segment.successor
      adjacentOffset = 0
    }
    if (adjacentIndex < 0) return false
    var adjacent = board.contour.segments[adjacentIndex]
    inwardX = adjacent.unclaimedX - adjacent.claimedX
    inwardY = adjacent.unclaimedY - adjacent.claimedY
    if (dx !== inwardX || dy !== inwardY) return false
    board.boundary = { segmentIndex: adjacentIndex, offset: adjacentOffset }
    segment = adjacent
  }
  var from = playerPosition(board)
  board.origin = { x: from.x, y: from.y }
  board.originBoundary = {
    segmentIndex: board.boundary.segmentIndex,
    offset: board.boundary.offset,
    edgeKey: segment.key,
    startPort: segment.startPort,
    endPort: segment.endPort,
    portFrom: segment.startPort,
    portTo: segment.endPort
  }
  var midpoint = { x: (segment.x1 + segment.x2) * 0.5,
                   y: (segment.y1 + segment.y2) * 0.5 }
  var targetCell = { x: segment.unclaimedX, y: segment.unclaimedY }
  board.connector = {
    start: {
      kind: "start", edgeKey: segment.key,
      from: { x: midpoint.x, y: midpoint.y },
      to: cellCenter(targetCell), cell: targetCell
    },
    final: null
  }
  board.lastDirection = { x: 0, y: 0 }
  board.mode = "drawing"
  var alignmentLength = pointDistance(from, midpoint)
  board.motion = alignmentLength > 0.000001
    ? { kind: "start-align", from: from, to: midpoint, t: 0,
        length: alignmentLength }
    : { kind: "start-connector", from: midpoint,
        to: cellCenter(targetCell), t: 0, length: 0.5,
        cell: targetCell }
  return true
}

function advanceBoundary(board, dx, dy, normalDistance) {
  if (Math.abs(dx) + Math.abs(dy) !== 1 || !boundaryStateIsValid(board))
    return movementResult(false, false, "direction-blocked")
  var remaining = Math.max(0, normalDistance)
  if (remaining === 0) return movementResult(false, false, "")
  var moved = false
  var epsilon = 0.000001

  while (remaining > epsilon) {
    var segment = board.contour.segments[board.boundary.segmentIndex]
    var direction = 0
    if (sameDirection(dx, dy, segment, 1)) direction = 1
    else if (sameDirection(dx, dy, segment, -1)) direction = -1

    if (board.boundary.offset >= 1 - epsilon && direction !== -1) {
      var successor = board.contour.segments[segment.successor]
      if (!sameDirection(dx, dy, successor, 1)) break
      board.boundary = { segmentIndex: segment.successor, offset: 0 }
      segment = successor
      direction = 1
    } else if (board.boundary.offset <= epsilon && direction !== 1) {
      var predecessor = board.contour.segments[segment.predecessor]
      if (!sameDirection(dx, dy, predecessor, -1)) break
      board.boundary = { segmentIndex: segment.predecessor, offset: 1 }
      segment = predecessor
      direction = -1
    } else if (direction === 0) {
      break
    }

    var available = direction > 0 ? 1 - board.boundary.offset
                                  : board.boundary.offset
    var amount = Math.min(remaining, available)
    board.boundary.offset = clamp01(board.boundary.offset + direction * amount)
    remaining -= amount
    moved = moved || amount > epsilon
    syncBoundaryPlayer(board)
    if (amount <= epsilon) break
  }
  syncBoundaryPlayer(board)
  return movementResult(moved, false, moved ? "boundary" : "direction-blocked")
}

function pressSpace(board) {
  if (board.mode === "retracting") {
    board.mode = "drawing"
  }
  return board.mode
}

function releaseSpace(board) {
  if (board.mode === "drawing" || board.mode === "closing") {
    board.mode = board.connector || board.trail.length > 0 || board.motion
      ? "retracting" : "boundary"
  }
  return board.mode
}

function cancelActiveDraw(board) {
  if (!board || board.mode === "boundary" || !board.originBoundary)
    return false
  var hadTrail = board.trail.length > 0
  for (var index = 0; index < board.trail.length; index++) {
    var point = board.trail[index]
    if (cellAt(board, point.x, point.y) === TRAIL)
      setCell(board, point.x, point.y, UNCLAIMED)
  }
  board.trail = []
  if (hadTrail) bumpTrailRevision(board)
  return restoreOriginBoundary(board)
}

function restoreOriginBoundary(board) {
  if (!board.originBoundary) return false
  board.boundary = {
    segmentIndex: board.originBoundary.segmentIndex,
    offset: board.originBoundary.offset
  }
  board.mode = "boundary"
  board.motion = null
  board.connector = null
  board.lastDirection = { x: 0, y: 0 }
  syncBoundaryPlayer(board)
  return true
}

function startAlignmentMotion(board, progress) {
  var segment = board.contour.segments[board.originBoundary.segmentIndex]
  var from = ContourEngine.position(board.contour,
    board.originBoundary.segmentIndex, board.originBoundary.offset)
  var midpoint = { x: (segment.x1 + segment.x2) * 0.5,
                   y: (segment.y1 + segment.y2) * 0.5 }
  var length = pointDistance(from, midpoint)
  if (length <= 0.000001) return false
  board.motion = { kind: "start-align", from: from, to: midpoint,
                   t: clamp01(progress), length: length }
  return true
}

function removeTrailTail(board) {
  var removed = board.trail.pop()
  if (removed) {
    setCell(board, removed.x, removed.y, UNCLAIMED)
    bumpTrailRevision(board)
  }
}

function advanceRetraction(board, normalDistance) {
  if (board.mode !== "retracting") return { moved: false, returned: false }
  var remaining = Math.max(0, normalDistance) * 1.5
  var moved = false
  var returned = false
  var epsilon = 0.000001
  while (remaining > epsilon && board.mode === "retracting") {
    if (!board.motion) {
      if (board.trail.length === 0) {
        if (!startAlignmentMotion(board, 1)) {
          returned = restoreOriginBoundary(board)
          break
        }
      } else if (board.trail.length === 1) {
        var start = board.connector.start
        board.motion = {
          kind: "start-connector", from: start.from, to: start.to,
          t: 1, length: 0.5, cell: start.cell
        }
      } else {
        var tail = board.trail[board.trail.length - 1]
        var previous = board.trail[board.trail.length - 2]
        board.motion = {
          kind: "trail-retract", from: cellCenter(previous),
          to: cellCenter(tail), t: 1, length: 1, cell: tail
        }
      }
    }
    var available = board.motion.t * board.motion.length
    var reverseAmount = Math.min(remaining, available)
    board.motion.t = clamp01(board.motion.t - reverseAmount / board.motion.length)
    remaining -= reverseAmount
    moved = moved || reverseAmount > epsilon
    if (board.motion.t > epsilon) break

    var completedKind = board.motion.kind
    if (completedKind === "trail-retract") {
      removeTrailTail(board)
      var newTail = board.trail[board.trail.length - 1]
      board.player = { x: newTail.x, y: newTail.y }
    } else if (completedKind === "start-connector") {
      removeTrailTail(board)
      board.player = { x: board.connector.start.cell.x,
                       y: board.connector.start.cell.y }
    } else if (completedKind === "final-connector") {
      board.connector.final = null
    } else if (completedKind === "start-align") {
      returned = restoreOriginBoundary(board)
      break
    }
    board.motion = null
  }
  if (board.mode === "retracting" && board.trail.length === 0 && !board.motion) {
    if (!startAlignmentMotion(board, 1)) returned = restoreOriginBoundary(board)
  }
  return { moved: moved, returned: returned }
}

function interfaceGeometry(fromCell, toCell) {
  var dx = toCell.x - fromCell.x
  var dy = toCell.y - fromCell.y
  var x1, y1, x2, y2
  if (dx !== 0) {
    x1 = dx > 0 ? fromCell.x + 1 : fromCell.x
    x2 = x1
    y1 = fromCell.y
    y2 = fromCell.y + 1
  } else {
    y1 = dy > 0 ? fromCell.y + 1 : fromCell.y
    y2 = y1
    x1 = fromCell.x
    x2 = fromCell.x + 1
  }
  return {
    key: x1 < x2 || (x1 === x2 && y1 < y2)
      ? x1 + "," + y1 + ":" + x2 + "," + y2
      : x2 + "," + y2 + ":" + x1 + "," + y1,
    midpoint: { x: (x1 + x2) * 0.5, y: (y1 + y2) * 0.5 }
  }
}

function startForwardMotion(board, dx, dy, drawIntent) {
  if (Math.abs(dx) + Math.abs(dy) !== 1)
    return "invalid-direction"

  var targetX = board.player.x + dx
  var targetY = board.player.y + dy
  if (!inBounds(board, targetX, targetY))
    return "out-of-bounds"

  var targetCell = cellAt(board, targetX, targetY)
  if (board.mode === "boundary") {
    return "direction-blocked"
  }

  if (board.mode !== "drawing")
    return "not-moving"

  if (board.lastDirection.x === -dx && board.lastDirection.y === -dy)
    return "direct-reverse"
  if (targetCell === TRAIL)
    return "self-cross"
  if (targetCell === CLAIMED && board.trail.length === 0)
    return "claimed"
  if (targetCell === CLAIMED) {
    var geometry = interfaceGeometry(board.player,
      { x: targetX, y: targetY })
    board.connector.final = {
      kind: "final", edgeKey: geometry.key,
      from: cellCenter(board.player), to: geometry.midpoint,
      unclaimedX: board.player.x, unclaimedY: board.player.y,
      claimedX: targetX, claimedY: targetY
    }
    board.motion = {
      kind: "final-connector", from: board.connector.final.from,
      to: board.connector.final.to, t: 0, length: 0.5
    }
  } else {
    board.motion = {
      kind: "draw", from: cellCenter(board.player),
      to: cellCenter({ x: targetX, y: targetY }), t: 0, length: 1,
      cell: { x: targetX, y: targetY }
    }
  }
  return ""
}

function commitForwardMotion(board) {
  var motion = board.motion
  if (motion.kind === "start-align") {
    var start = board.connector.start
    board.motion = { kind: "start-connector", from: start.from, to: start.to,
                     t: 0, length: 0.5, cell: start.cell }
    return movementResult(true, false, "moving")
  }
  if (motion.kind === "start-connector") {
    board.player = { x: motion.cell.x, y: motion.cell.y }
    board.motion = null
    if (cellAt(board, motion.cell.x, motion.cell.y) !== TRAIL) {
      board.trail.push({ x: motion.cell.x, y: motion.cell.y })
      setCell(board, motion.cell.x, motion.cell.y, TRAIL)
      bumpTrailRevision(board)
    }
    return movementResult(true, false, "drawing")
  }
  if (motion.kind === "trail-retract") {
    board.motion = null
    return movementResult(true, false, "drawing")
  }
  if (motion.kind === "final-connector") {
    board.mode = "closing"
    return movementResult(true, true, "closed")
  }
  var fromCell = { x: board.player.x, y: board.player.y }
  board.player = { x: motion.cell.x, y: motion.cell.y }
  board.motion = null
  board.lastDirection = { x: board.player.x - fromCell.x,
                          y: board.player.y - fromCell.y }
  if (cellAt(board, board.player.x, board.player.y) !== TRAIL) {
    board.trail.push({ x: board.player.x, y: board.player.y })
    setCell(board, board.player.x, board.player.y, TRAIL)
    bumpTrailRevision(board)
  }
  return movementResult(true, false, "drawing")
}

function advancePlayer(board, dx, dy, normalDistance, drawIntent,
                       allowAdjacentDraw) {
  if (allowAdjacentDraw === undefined) allowAdjacentDraw = true
  if (board.mode === "boundary") {
    if (drawIntent && boundaryStateIsValid(board)
        && startBoundaryDraw(board, dx, dy, allowAdjacentDraw)) {
      // Continue below so the first draw edge consumes this frame's distance.
    } else {
      return advanceBoundary(board, dx, dy, normalDistance)
    }
  }
  if (board.mode === "retracting") {
    var retraction = advanceRetraction(board, normalDistance)
    return movementResult(retraction.moved, false, retraction.returned ? "returned" : "retracting")
  }
  var remaining = Math.max(0, normalDistance)
  var moved = false
  var lastReason = ""
  if (remaining === 0 && !board.motion) {
    var zeroDistanceReason = startForwardMotion(board, dx, dy, drawIntent)
    if (zeroDistanceReason)
      return movementResult(false, false, zeroDistanceReason)
  }
  while (remaining > 0) {
    if (!board.motion) {
      var blockedReason = startForwardMotion(board, dx, dy, drawIntent)
      if (blockedReason) return movementResult(moved, false, blockedReason)
    }
    var amount = Math.min(remaining,
      (1 - board.motion.t) * board.motion.length)
    board.motion.t = clamp01(board.motion.t + amount / board.motion.length)
    remaining -= amount
    moved = moved || amount > 0
    if (board.motion.t < 1 - 0.000001) break
    var result = commitForwardMotion(board)
    lastReason = result.reason
    if (result.closed) return result
  }
  return movementResult(moved, false, lastReason || (moved ? "moving" : ""))
}

function stepPlayer(board, dx, dy, drawIntent) {
  return advancePlayer(board, dx, dy, 1, drawIntent)
}

function activeTrailSegments(board) {
  if (!board.connector || !board.connector.start) return []
  var points = []
  var start = board.connector.start
  points.push({ x: start.from.x, y: start.from.y })
  if (board.trail.length > 0) {
    for (var trailIndex = 0; trailIndex < board.trail.length; trailIndex++)
      points.push(cellCenter(board.trail[trailIndex]))
  } else if (board.motion && board.motion.kind === "start-connector") {
    points.push(playerPosition(board))
  }

  if (board.motion) {
    if (board.motion.kind === "draw" || board.motion.kind === "final-connector")
      points.push(playerPosition(board))
    else if ((board.motion.kind === "trail-retract"
              || board.motion.kind === "start-connector") && points.length > 1)
      points[points.length - 1] = playerPosition(board)
  }

  var segments = []
  for (var index = 1; index < points.length; index++) {
    if (pointDistance(points[index - 1], points[index]) <= 0.000001) continue
    segments.push({ x1: points[index - 1].x, y1: points[index - 1].y,
                    x2: points[index].x, y2: points[index].y })
  }
  return segments
}

function activeTrailContactSegments(board) {
  if (!board.connector || !board.connector.start) return []
  var segments = []
  var start = board.connector.start
  var firstEnd = null
  if (board.trail.length > 0) {
    firstEnd = cellCenter(board.trail[0])
    if (board.trail.length === 1 && board.motion
        && (board.motion.kind === "trail-retract"
            || board.motion.kind === "start-connector"))
      firstEnd = playerPosition(board)
  } else if (board.motion && board.motion.kind === "start-connector") {
    firstEnd = playerPosition(board)
  }
  if (firstEnd && pointDistance(start.from, firstEnd) > 0.000001)
    segments.push({ x1: start.from.x, y1: start.from.y,
                    x2: firstEnd.x, y2: firstEnd.y })

  if (board.trail.length > 0 && board.motion
      && (board.motion.kind === "draw"
          || board.motion.kind === "final-connector")) {
    var tail = cellCenter(board.trail[board.trail.length - 1])
    var liveEnd = playerPosition(board)
    if (pointDistance(tail, liveEnd) > 0.000001)
      segments.push({ x1: tail.x, y1: tail.y,
                      x2: liveEnd.x, y2: liveEnd.y })
  }
  return segments
}

function compressedActiveTrailSegments(board, presentedEndpoint) {
  if (!board.connector || !board.connector.start) return []
  var segments = []
  var epsilon = 0.000001
  var pointCount = 1 + board.trail.length
  if (board.trail.length === 0 && board.motion
      && board.motion.kind === "start-connector") pointCount++
  else if (board.trail.length > 0 && board.motion
      && (board.motion.kind === "draw"
          || board.motion.kind === "final-connector")) pointCount++

  var pointIndex = 0
  var previousX = 0
  var previousY = 0
  var hasPrevious = false
  function appendPoint(x, y) {
    if (presentedEndpoint && pointIndex === pointCount - 1) {
      x = presentedEndpoint.x
      y = presentedEndpoint.y
    }
    pointIndex++
    if (!hasPrevious) {
      previousX = x
      previousY = y
      hasPrevious = true
      return
    }
    var dx = x - previousX
    var dy = y - previousY
    if (Math.abs(dx) <= epsilon && Math.abs(dy) <= epsilon) {
      previousX = x
      previousY = y
      return
    }
    var previous = segments.length > 0 ? segments[segments.length - 1] : null
    if (previous) {
      var previousDx = previous.x2 - previous.x1
      var previousDy = previous.y2 - previous.y1
      var collinear = Math.abs(previousDx * dy - previousDy * dx) <= epsilon
      var sameDirection = previousDx * dx + previousDy * dy > 0
      if (collinear && sameDirection) {
        previous.x2 = x
        previous.y2 = y
        previousX = x
        previousY = y
        return
      }
    }
    segments.push({ x1: previousX, y1: previousY, x2: x, y2: y })
    previousX = x
    previousY = y
  }

  var start = board.connector.start
  appendPoint(start.from.x, start.from.y)
  var livePosition = board.motion ? playerPosition(board) : null
  for (var trailIndex = 0; trailIndex < board.trail.length; trailIndex++) {
    var point = board.trail[trailIndex]
    var pointX = point.x + 0.5
    var pointY = point.y + 0.5
    if (trailIndex === board.trail.length - 1 && board.motion
        && (board.motion.kind === "trail-retract"
            || board.motion.kind === "start-connector")) {
      pointX = livePosition.x
      pointY = livePosition.y
    }
    appendPoint(pointX, pointY)
  }
  if (board.trail.length === 0 && board.motion
      && board.motion.kind === "start-connector")
    appendPoint(livePosition.x, livePosition.y)
  else if (board.trail.length > 0 && board.motion
      && (board.motion.kind === "draw"
          || board.motion.kind === "final-connector"))
    appendPoint(livePosition.x, livePosition.y)
  return segments
}

function claimedRatio(board) {
  var claimed = 0
  for (var y = 1; y < board.height - 1; y++)
    for (var x = 1; x < board.width - 1; x++)
      if (cellAt(board, x, y) === CLAIMED) claimed++
  return claimed / ((board.width - 2) * (board.height - 2))
}

function componentContaining(components, x, y) {
  for (var componentIndex = 0; componentIndex < components.length; componentIndex++) {
    var component = components[componentIndex]
    for (var pointIndex = 0; pointIndex < component.length; pointIndex++)
      if (component[pointIndex].x === x && component[pointIndex].y === y)
        return componentIndex
  }
  return -1
}

function largestComponentIndex(components) {
  var retainedIndex = -1
  var retainedSize = -1
  for (var componentIndex = 0; componentIndex < components.length; componentIndex++) {
    if (components[componentIndex].length > retainedSize) {
      retainedIndex = componentIndex
      retainedSize = components[componentIndex].length
    }
  }
  return retainedIndex
}

function bindClosureBoundary(board, finalConnector, retainedCells) {
  if (!finalConnector || board.contour.segments.length === 0) return false
  var directIndex = board.contour.segmentByKey[finalConnector.edgeKey]
  if (directIndex !== undefined) {
    var direct = board.contour.segments[directIndex]
    if (retainedCells[indexOf(board, direct.unclaimedX, direct.unclaimedY)]) {
      board.boundary = { segmentIndex: directIndex, offset: 0.5 }
      syncBoundaryPlayer(board)
      return true
    }
  }

  var bestIndex = -1
  var bestDistance = Infinity
  var bestKey = ""
  for (var index = 0; index < board.contour.segments.length; index++) {
    var segment = board.contour.segments[index]
    if (!retainedCells[indexOf(board, segment.unclaimedX, segment.unclaimedY)])
      continue
    var touchesClosure = (segment.claimedX === finalConnector.unclaimedX
                          && segment.claimedY === finalConnector.unclaimedY)
      || (segment.claimedX === finalConnector.claimedX
          && segment.claimedY === finalConnector.claimedY)
    if (!touchesClosure) continue
    var midpointX = (segment.x1 + segment.x2) * 0.5
    var midpointY = (segment.y1 + segment.y2) * 0.5
    var deltaX = midpointX - finalConnector.to.x
    var deltaY = midpointY - finalConnector.to.y
    var distance = deltaX * deltaX + deltaY * deltaY
    if (distance < bestDistance
        || (distance === bestDistance && segment.key < bestKey)) {
      bestIndex = index
      bestDistance = distance
      bestKey = segment.key
    }
  }
  if (bestIndex < 0) return false
  board.boundary = { segmentIndex: bestIndex, offset: 0.5 }
  syncBoundaryPlayer(board)
  return true
}

function resolveClosure(board, boss, minorEnemies) {
  minorEnemies = minorEnemies || []
  var finalConnector = board.connector ? board.connector.final : null
  var claimed = 0
  var removedEnemies = []
  var newlyClaimed = {}
  for (var trailIndex = 0; trailIndex < board.trail.length; trailIndex++) {
    var trailPoint = board.trail[trailIndex]
    if (cellAt(board, trailPoint.x, trailPoint.y) !== CLAIMED) {
      newlyClaimed[indexOf(board, trailPoint.x, trailPoint.y)] = true
      claimed++
    }
    setCell(board, trailPoint.x, trailPoint.y, CLAIMED)
  }

  var visited = new Array(board.width * board.height).fill(false)
  var directions = [{ x: 1, y: 0 }, { x: -1, y: 0 }, { x: 0, y: 1 }, { x: 0, y: -1 }]
  var components = []
  for (var y = 1; y < board.height - 1; y++) {
    for (var x = 1; x < board.width - 1; x++) {
      var startIndex = indexOf(board, x, y)
      if (visited[startIndex] || cellAt(board, x, y) !== UNCLAIMED) continue
      var component = []
      var queue = [{ x: x, y: y }]
      var head = 0
      visited[startIndex] = true
      while (head < queue.length) {
        var point = queue[head++]
        component.push(point)
        for (var directionIndex = 0; directionIndex < directions.length; directionIndex++) {
          var nextX = point.x + directions[directionIndex].x
          var nextY = point.y + directions[directionIndex].y
          var nextIndex = indexOf(board, nextX, nextY)
          if (nextX > 0 && nextY > 0 && nextX < board.width - 1 && nextY < board.height - 1 &&
              !visited[nextIndex] && cellAt(board, nextX, nextY) === UNCLAIMED) {
            visited[nextIndex] = true
            queue.push({ x: nextX, y: nextY })
          }
        }
      }
      components.push(component)
    }
  }

  var retainedIndex = boss
    ? componentContaining(components, Math.round(boss.x), Math.round(boss.y)) : -1
  if (retainedIndex < 0) retainedIndex = largestComponentIndex(components)
  var retainedCells = ({})
  if (retainedIndex >= 0) {
    for (var retainedOffset = 0;
         retainedOffset < components[retainedIndex].length; retainedOffset++) {
      var retainedPoint = components[retainedIndex][retainedOffset]
      retainedCells[indexOf(board, retainedPoint.x, retainedPoint.y)] = true
    }
  }

  for (var fillIndex = 0; fillIndex < components.length; fillIndex++) {
    if (fillIndex === retainedIndex) continue
    var filledComponent = components[fillIndex]
    for (var pointIndex = 0; pointIndex < filledComponent.length; pointIndex++) {
      var filledPoint = filledComponent[pointIndex]
      setCell(board, filledPoint.x, filledPoint.y, CLAIMED)
      newlyClaimed[indexOf(board, filledPoint.x, filledPoint.y)] = true
      claimed++
    }
  }

  var enemyIndex = 0
  while (enemyIndex < minorEnemies.length) {
    var enemy = minorEnemies[enemyIndex]
    var enemyX = Math.round(enemy.x)
    var enemyY = Math.round(enemy.y)
    if (inBounds(board, enemyX, enemyY) && newlyClaimed[indexOf(board, enemyX, enemyY)]) {
      removedEnemies.push(enemy)
      minorEnemies.splice(enemyIndex, 1)
    } else {
      enemyIndex++
    }
  }

  if (board.trail.length > 0) bumpTrailRevision(board)
  board.trail = []
  board.mode = "boundary"
  board.motion = null
  board.lastDirection = { x: 0, y: 0 }
  board.claimedInterior = Math.round(claimedRatio(board) * (board.width - 2) * (board.height - 2))
  if (claimed > 0) {
    rebuildContour(board)
    bindClosureBoundary(board, finalConnector, retainedCells)
  }
  board.connector = null
  return { claimed: claimed, ratio: claimedRatio(board), removedEnemies: removedEnemies,
    newlyClaimed: newlyClaimed }
}

function createPrimaryEnemy(x, y, vx, vy, speed) {
  var length = Math.sqrt(vx * vx + vy * vy)
  if (length === 0) { vx = 1; vy = 0; length = 1 }
  return { x: x, y: y, vx: vx / length, vy: vy / length, speed: speed, redirectProgress: 0 }
}

function createSpark(cycleIndex, direction, speed) {
  return {
    cycleIndex: cycleIndex,
    segmentIndex: -1,
    offset: direction < 0 ? 1 : 0,
    direction: direction < 0 ? -1 : 1,
    speed: speed
  }
}

function nextDirectionChoice(board, count) {
  board.directionSeed = (board.directionSeed * 1664525 + 1013904223) >>> 0
  return count > 0 ? board.directionSeed % count : 0
}

function nearestTrailDirection(board, x, y) {
  var nearest = null
  var nearestDistance = Infinity
  for (var i = 0; i < board.trail.length; i++) {
    var dx = board.trail[i].x - x
    var dy = board.trail[i].y - y
    var distance = dx * dx + dy * dy
    if (distance < nearestDistance) {
      nearestDistance = distance
      nearest = { x: dx, y: dy }
    }
  }
  if (!nearest || nearestDistance === 0) return { x: 0, y: 0 }
  var length = Math.sqrt(nearestDistance)
  return { x: nearest.x / length, y: nearest.y / length }
}

function redirectEnemy(board, enemy, trailBias) {
  var candidates = [
    { x: 1, y: 0 }, { x: -1, y: 0 }, { x: 0, y: 1 }, { x: 0, y: -1 }
  ]
  var open = []
  for (var i = 0; i < candidates.length; i++) {
    if (candidates[i].x * enemy.vx + candidates[i].y * enemy.vy > 0.999) continue
    var candidateX = Math.round(enemy.x + candidates[i].x * 0.4)
    var candidateY = Math.round(enemy.y + candidates[i].y * 0.4)
    if (cellAt(board, candidateX, candidateY) !== CLAIMED) open.push(candidates[i])
  }
  var selected = open.length ? open[nextDirectionChoice(board, open.length)] : { x: -enemy.vx, y: -enemy.vy }
  if (trailBias > 0 && board.trail.length > 0) {
    var bias = Math.min(1, Math.max(0, trailBias))
    var towardTrail = nearestTrailDirection(board, enemy.x, enemy.y)
    selected.x = selected.x * (1 - bias) + towardTrail.x * bias
    selected.y = selected.y * (1 - bias) + towardTrail.y * bias
  }
  var length = Math.sqrt(selected.x * selected.x + selected.y * selected.y)
  if (length === 0) { selected.x = -enemy.vx; selected.y = -enemy.vy; length = 1 }
  enemy.vx = selected.x / length
  enemy.vy = selected.y / length
}

function primaryCollision(board, enemy) {
  var x = Math.round(enemy.x)
  var y = Math.round(enemy.y)
  if (cellAt(board, x, y) === TRAIL) return "primary-trail"
  var playerPoint = playerPosition(board)
  var playerDx = enemy.x - playerPoint.x
  var playerDy = enemy.y - playerPoint.y
  if (playerDx * playerDx + playerDy * playerDy <= 0.25)
    return "primary-player"
  return ""
}

function advancePrimaryEnemy(board, enemy, dt, speedMultiplierValue, trailBias, redirectRate) {
  redirectRate = Math.max(0, Number(redirectRate) || 0)
  enemy.redirectProgress = Math.max(0, Number(enemy.redirectProgress) || 0) + Math.max(0, dt) * redirectRate
  while (enemy.redirectProgress >= 1) {
    redirectEnemy(board, enemy, trailBias)
    enemy.redirectProgress -= 1
  }
  var distance = Math.max(0, enemy.speed * speedMultiplierValue * dt)
  var steps = Math.max(1, Math.ceil(distance / 0.4))
  var stepDistance = steps > 0 ? distance / steps : 0
  for (var step = 0; step < steps; step++) {
    var collision = primaryCollision(board, enemy)
    if (collision) return collision
    var nextX = enemy.x + enemy.vx * stepDistance
    var nextY = enemy.y + enemy.vy * stepDistance
    if (cellAt(board, Math.round(nextX), Math.round(nextY)) === CLAIMED) {
      redirectEnemy(board, enemy, 0)
      nextX = enemy.x + enemy.vx * stepDistance
      nextY = enemy.y + enemy.vy * stepDistance
      if (cellAt(board, Math.round(nextX), Math.round(nextY)) === CLAIMED) continue
    }
    enemy.x = nextX
    enemy.y = nextY
    collision = primaryCollision(board, enemy)
    if (collision) return collision
  }
  return ""
}

function sparkPosition(board, spark) {
  if (!board.contour || spark.segmentIndex < 0
      || spark.segmentIndex >= board.contour.segments.length) return null
  return ContourEngine.position(board.contour, spark.segmentIndex, spark.offset)
}

function sparkTouchesPlayer(board, spark) {
  var sparkPoint = sparkPosition(board, spark)
  if (!sparkPoint) return false
  var playerPoint = playerPosition(board)
  var dx = sparkPoint.x - playerPoint.x
  var dy = sparkPoint.y - playerPoint.y
  return dx * dx + dy * dy <= 0.25
}

function advanceSpark(board, spark, dt, speedMultiplierValue) {
  var cycles = board.contour ? board.contour.cycles : []
  var cycle = cycles[spark.cycleIndex]
  if (!cycle || cycle.length === 0) return ""
  if (cycle.indexOf(spark.segmentIndex) < 0) {
    spark.segmentIndex = cycle[0]
    spark.offset = spark.direction < 0 ? 1 : 0
  }
  if (sparkTouchesPlayer(board, spark)) return "spark-player"

  var remaining = Math.max(0, spark.speed * speedMultiplierValue * dt)
  while (remaining > 0.000001) {
    var available = spark.direction > 0 ? 1 - spark.offset : spark.offset
    var amount = Math.min(remaining, available)
    spark.offset = clamp01(spark.offset + spark.direction * amount)
    remaining -= amount
    if (sparkTouchesPlayer(board, spark)) return "spark-player"
    if (amount + 0.000001 < available) break
    var segment = board.contour.segments[spark.segmentIndex]
    spark.segmentIndex = spark.direction > 0
      ? segment.successor : segment.predecessor
    spark.offset = spark.direction > 0 ? 0 : 1
    if (sparkTouchesPlayer(board, spark)) return "spark-player"
  }
  return ""
}

function advanceEnemies(board, enemies, sparks, dt, speedMultiplierValue, trailBias, redirectRate) {
  for (var enemyIndex = 0; enemyIndex < enemies.length; enemyIndex++) {
    var primaryReason = advancePrimaryEnemy(board, enemies[enemyIndex], dt, speedMultiplierValue,
      trailBias, redirectRate || 0)
    if (primaryReason) return { hit: true, reason: primaryReason }
  }
  for (var sparkIndex = 0; sparkIndex < sparks.length; sparkIndex++) {
    var sparkReason = advanceSpark(board, sparks[sparkIndex], dt, speedMultiplierValue)
    if (sparkReason) return { hit: true, reason: sparkReason }
  }
  return { hit: false, reason: "" }
}

function speedMultiplier(elapsedFraction, base, ramp) {
  return base * (1 + Math.min(1, Math.max(0, elapsedFraction)) * Math.min(0.35, ramp))
}
