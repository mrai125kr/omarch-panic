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
    lastDirection: { x: 0, y: 0 }, claimedInterior: 0,
    directionSeed: 1, boundaryPaths: []
  }
  for (var x = 0; x < width; x++) { setCell(board, x, 0, CLAIMED); setCell(board, x, height - 1, CLAIMED) }
  for (var y = 0; y < height; y++) { setCell(board, 0, y, CLAIMED); setCell(board, width - 1, y, CLAIMED) }
  return board
}

function indexOf(board, x, y) { return y * board.width + x }
function inBounds(board, x, y) { return x >= 0 && y >= 0 && x < board.width && y < board.height }
function cellAt(board, x, y) { return inBounds(board, x, y) ? board.cells[indexOf(board, x, y)] : CLAIMED }
function setCell(board, x, y, value) { board.cells[indexOf(board, x, y)] = value }
function setCellForTest(board, x, y, value) { setCell(board, x, y, value) }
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

function claimedRatio(board) {
  var claimed = 0
  for (var y = 1; y < board.height - 1; y++)
    for (var x = 1; x < board.width - 1; x++)
      if (cellAt(board, x, y) === CLAIMED) claimed++
  return claimed / ((board.width - 2) * (board.height - 2))
}

function resolveClosure(board, primaryEnemies) {
  primaryEnemies = primaryEnemies || []
  var claimed = 0
  var removedEnemies = []
  for (var trailIndex = 0; trailIndex < board.trail.length; trailIndex++) {
    var trailPoint = board.trail[trailIndex]
    if (cellAt(board, trailPoint.x, trailPoint.y) !== CLAIMED) claimed++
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

  var retainedIndex = -1
  var retainedSize = -1
  for (var componentIndex = 0; componentIndex < components.length; componentIndex++) {
    if (components[componentIndex].length > retainedSize) {
      retainedIndex = componentIndex
      retainedSize = components[componentIndex].length
    }
  }

  var newlyClaimed = {}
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
  while (enemyIndex < primaryEnemies.length) {
    var enemy = primaryEnemies[enemyIndex]
    var enemyX = Math.round(enemy.x)
    var enemyY = Math.round(enemy.y)
    if (inBounds(board, enemyX, enemyY) && newlyClaimed[indexOf(board, enemyX, enemyY)]) {
      removedEnemies.push(enemy)
      primaryEnemies.splice(enemyIndex, 1)
    } else {
      enemyIndex++
    }
  }

  board.trail = []
  board.mode = "boundary"
  board.retractProgress = 0
  board.lastDirection = { x: 0, y: 0 }
  board.claimedInterior = Math.round(claimedRatio(board) * (board.width - 2) * (board.height - 2))
  if (claimed > 0) board.boundaryPaths = rebuildBoundaryPath(board)
  return { claimed: claimed, ratio: claimedRatio(board), removedEnemies: removedEnemies }
}

function createPrimaryEnemy(x, y, vx, vy, speed) {
  var length = Math.sqrt(vx * vx + vy * vy)
  if (length === 0) { vx = 1; vy = 0; length = 1 }
  return { x: x, y: y, vx: vx / length, vy: vy / length, speed: speed }
}

function createSpark(pathIndex, direction, speed) {
  return { path: pathIndex, index: 0, direction: direction < 0 ? -1 : 1, progress: 0, speed: speed }
}

function isBoundaryCell(board, x, y) {
  if (cellAt(board, x, y) !== CLAIMED) return false
  return cellAt(board, x + 1, y) === UNCLAIMED || cellAt(board, x - 1, y) === UNCLAIMED ||
         cellAt(board, x, y + 1) === UNCLAIMED || cellAt(board, x, y - 1) === UNCLAIMED
}

function rebuildBoundaryPath(board) {
  var boundary = {}
  var points = []
  for (var y = 0; y < board.height; y++) {
    for (var x = 0; x < board.width; x++) {
      if (isBoundaryCell(board, x, y)) {
        boundary[indexOf(board, x, y)] = true
        points.push({ x: x, y: y })
      }
    }
  }

  var paths = []
  var visited = {}
  var directions = [{ x: 1, y: 0 }, { x: 0, y: 1 }, { x: -1, y: 0 }, { x: 0, y: -1 }]
  function walk(point, path) {
    var pointIndex = indexOf(board, point.x, point.y)
    visited[pointIndex] = true
    path.push({ x: point.x, y: point.y })
    for (var i = 0; i < directions.length; i++) {
      var next = { x: point.x + directions[i].x, y: point.y + directions[i].y }
      var nextIndex = indexOf(board, next.x, next.y)
      if (boundary[nextIndex] && !visited[nextIndex]) {
        walk(next, path)
        path.push({ x: point.x, y: point.y })
      }
    }
  }
  for (var pointIndex = 0; pointIndex < points.length; pointIndex++) {
    var point = points[pointIndex]
    if (visited[indexOf(board, point.x, point.y)]) continue
    var path = []
    walk(point, path)
    if (path.length > 0) paths.push(path)
  }
  board.boundaryPaths = paths
  return paths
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
    { x: -enemy.vx, y: enemy.vy },
    { x: enemy.vx, y: -enemy.vy },
    { x: -enemy.vx, y: -enemy.vy }
  ]
  var open = []
  for (var i = 0; i < candidates.length; i++) {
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
  if (x === board.player.x && y === board.player.y) return "primary-player"
  return ""
}

function advancePrimaryEnemy(board, enemy, dt, speedMultiplierValue, trailBias) {
  var distance = Math.max(0, enemy.speed * speedMultiplierValue * dt)
  var steps = Math.max(1, Math.ceil(distance / 0.4))
  var stepDistance = steps > 0 ? distance / steps : 0
  for (var step = 0; step < steps; step++) {
    var collision = primaryCollision(board, enemy)
    if (collision) return collision
    var nextX = enemy.x + enemy.vx * stepDistance
    var nextY = enemy.y + enemy.vy * stepDistance
    if (cellAt(board, Math.round(nextX), Math.round(nextY)) === CLAIMED) {
      redirectEnemy(board, enemy, trailBias)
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

function advanceSpark(board, spark, dt, speedMultiplierValue) {
  var paths = board.boundaryPaths || []
  var path = paths[spark.path]
  if (!path || path.length === 0) return ""
  spark.progress += Math.max(0, spark.speed * speedMultiplierValue * dt)
  while (spark.progress >= 1) {
    spark.index = (spark.index + spark.direction + path.length) % path.length
    spark.progress -= 1
    var point = path[spark.index]
    if (point.x === board.player.x && point.y === board.player.y) return "spark-player"
  }
  var current = path[spark.index % path.length]
  return current.x === board.player.x && current.y === board.player.y ? "spark-player" : ""
}

function advanceEnemies(board, enemies, sparks, dt, speedMultiplierValue, trailBias) {
  for (var enemyIndex = 0; enemyIndex < enemies.length; enemyIndex++) {
    var primaryReason = advancePrimaryEnemy(board, enemies[enemyIndex], dt, speedMultiplierValue, trailBias)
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
