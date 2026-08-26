.pragma library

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
    origin: { x: startX, y: startY },
    mode: "boundary", trail: [], retractProgress: 0,
    lastDirection: { x: 0, y: 0 }, claimedInterior: 0
  }
  for (var x = 0; x < width; x++) { setCell(board, x, 0, CLAIMED); setCell(board, x, height - 1, CLAIMED) }
  for (var y = 0; y < height; y++) { setCell(board, 0, y, CLAIMED); setCell(board, width - 1, y, CLAIMED) }
  return board
}

function indexOf(board, x, y) { return y * board.width + x }
function inBounds(board, x, y) { return x >= 0 && y >= 0 && x < board.width && y < board.height }
function cellAt(board, x, y) { return inBounds(board, x, y) ? board.cells[indexOf(board, x, y)] : CLAIMED }
function setCell(board, x, y, value) { board.cells[indexOf(board, x, y)] = value }
function trailCells(board) { return board.trail.map(function(point) { return { x: point.x, y: point.y } }) }

function movementResult(moved, closed, reason) {
  return { moved: moved, closed: closed, hit: false, reason: reason }
}

function pressSpace(board) {
  if (board.mode === "retracting") {
    board.mode = "drawing"
    board.retractProgress = 0
  } else if (board.mode === "boundary") {
    board.mode = "drawing"
    board.origin = { x: board.player.x, y: board.player.y }
    board.lastDirection = { x: 0, y: 0 }
  }
  return board.mode
}

function releaseSpace(board) {
  if (board.mode === "drawing")
    board.mode = board.trail.length > 0 ? "retracting" : "boundary"
  return board.mode
}

function advanceRetraction(board, normalDistance) {
  if (board.mode !== "retracting") return { moved: false, returned: false }
  board.retractProgress += normalDistance * 1.5
  var removed = 0
  while (board.retractProgress >= 1 && board.trail.length > 0) {
    var point = board.trail.pop()
    setCell(board, point.x, point.y, UNCLAIMED)
    board.retractProgress -= 1
    removed++
    var tail = board.trail.length ? board.trail[board.trail.length - 1] : board.origin
    board.player = { x: tail.x, y: tail.y }
  }
  if (board.trail.length === 0) {
    board.player = { x: board.origin.x, y: board.origin.y }
    board.mode = "boundary"
    board.retractProgress = 0
    board.lastDirection = { x: 0, y: 0 }
    return { moved: removed > 0, returned: true }
  }
  return { moved: removed > 0, returned: false }
}

function stepPlayer(board, dx, dy) {
  if (Math.abs(dx) + Math.abs(dy) !== 1)
    return movementResult(false, false, "invalid-direction")

  var targetX = board.player.x + dx
  var targetY = board.player.y + dy
  if (!inBounds(board, targetX, targetY))
    return movementResult(false, false, "out-of-bounds")

  var targetCell = cellAt(board, targetX, targetY)
  if (board.mode === "boundary") {
    if (targetCell !== CLAIMED)
      return movementResult(false, false, "unclaimed")
    board.player = { x: targetX, y: targetY }
    return movementResult(true, false, "boundary")
  }

  if (board.mode !== "drawing")
    return movementResult(false, false, "not-moving")

  if (board.lastDirection.x === -dx && board.lastDirection.y === -dy)
    return movementResult(false, false, "direct-reverse")
  if (targetCell === TRAIL)
    return movementResult(false, false, "self-cross")
  if (targetCell === CLAIMED) {
    if (board.trail.length === 0)
      return movementResult(false, false, "claimed")
    board.player = { x: targetX, y: targetY }
    board.lastDirection = { x: dx, y: dy }
    return movementResult(true, true, "closed")
  }

  board.player = { x: targetX, y: targetY }
  board.lastDirection = { x: dx, y: dy }
  board.trail.push({ x: targetX, y: targetY })
  setCell(board, targetX, targetY, TRAIL)
  return movementResult(true, false, "drawing")
}
