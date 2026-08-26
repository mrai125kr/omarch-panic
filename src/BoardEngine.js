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
    mode: "boundary", trail: [], motion: null, lastBoundaryMotion: null,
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

function clamp01(value) { return Math.max(0, Math.min(1, value)) }

function playerPosition(board) {
  if (!board.motion) return { x: board.player.x, y: board.player.y }
  var t = clamp01(board.motion.t)
  return {
    x: board.motion.from.x + (board.motion.to.x - board.motion.from.x) * t,
    y: board.motion.from.y + (board.motion.to.y - board.motion.from.y) * t
  }
}

function unclaimedNeighborDirections(board, x, y) {
  var directions = [
    { x: 1, y: 0 }, { x: -1, y: 0 },
    { x: 0, y: 1 }, { x: 0, y: -1 }
  ]
  var unclaimed = []
  for (var index = 0; index < directions.length; index++) {
    var direction = directions[index]
    if (cellAt(board, x + direction.x, y + direction.y) === UNCLAIMED)
      unclaimed.push(direction)
  }
  return unclaimed
}

function outerDiagonalUnclaimedDirections(board, x, y) {
  var candidates = []
  if (y === 0 || y === board.height - 1) {
    var inwardY = y === 0 ? 1 : -1
    candidates.push({ x: -1, y: inwardY }, { x: 1, y: inwardY })
  }
  if (x === 0 || x === board.width - 1) {
    var inwardX = x === 0 ? 1 : -1
    candidates.push({ x: inwardX, y: -1 }, { x: inwardX, y: 1 })
  }
  var unclaimed = []
  var seen = {}
  for (var index = 0; index < candidates.length; index++) {
    var direction = candidates[index]
    var key = direction.x + "," + direction.y
    if (!seen[key] && cellAt(board, x + direction.x, y + direction.y) === UNCLAIMED) {
      seen[key] = true
      unclaimed.push(direction)
    }
  }
  return unclaimed
}

function boundaryContourAnchor(board, point) {
  var directions = unclaimedNeighborDirections(board, point.x, point.y)
  var offsetX = 0
  var offsetY = 0
  for (var index = 0; index < directions.length; index++) {
    offsetX += directions[index].x * 0.5
    offsetY += directions[index].y * 0.5
  }
  if (directions.length === 0) {
    var diagonals = outerDiagonalUnclaimedDirections(board, point.x, point.y)
    if (diagonals.length === 1) {
      offsetX = diagonals[0].x * 0.5
      offsetY = diagonals[0].y * 0.5
    }
  }
  return { x: point.x + offsetX, y: point.y + offsetY }
}

function isNavigableBoundaryCell(board, x, y) {
  if (cellAt(board, x, y) !== CLAIMED) return false
  var directions = unclaimedNeighborDirections(board, x, y)
  if (directions.length === 1) return true
  if (directions.length === 2) {
    return directions[0].x + directions[1].x !== 0 ||
      directions[0].y + directions[1].y !== 0
  }
  if (directions.length !== 0) return false
  return outerDiagonalUnclaimedDirections(board, x, y).length === 1
}

function samePoint(first, second) {
  return Math.abs(first.x - second.x) < 0.0001 &&
    Math.abs(first.y - second.y) < 0.0001
}

function boundaryTravelTarget(board, dx, dy) {
  var current = { x: board.player.x, y: board.player.y }
  var currentAnchor = boundaryContourAnchor(board, current)
  var directions = [
    { x: 1, y: 0 }, { x: -1, y: 0 },
    { x: 0, y: 1 }, { x: 0, y: -1 }
  ]
  var diagonals = [
    { x: 1, y: 1 }, { x: 1, y: -1 },
    { x: -1, y: 1 }, { x: -1, y: -1 }
  ]
  var best = null
  var bestDistance = Infinity
  function consider(point) {
    if (point.x === current.x && point.y === current.y) return
    if (!isNavigableBoundaryCell(board, point.x, point.y)) return
    var anchor = boundaryContourAnchor(board, point)
    var deltaX = anchor.x - currentAnchor.x
    var deltaY = anchor.y - currentAnchor.y
    var forward = deltaX * dx + deltaY * dy
    var sideways = deltaX * dy - deltaY * dx
    if (forward <= 0.0001 || Math.abs(sideways) >= 0.0001) return
    var canonical = { x: point.x, y: point.y }
    var canonicalProgress = point.x * dx + point.y * dy
    for (var peerIndex = 0; peerIndex < diagonals.length; peerIndex++) {
      var peerDirection = diagonals[peerIndex]
      var peer = { x: point.x + peerDirection.x, y: point.y + peerDirection.y }
      if (!isNavigableBoundaryCell(board, peer.x, peer.y) ||
          !samePoint(boundaryContourAnchor(board, peer), anchor)) continue
      var peerProgress = peer.x * dx + peer.y * dy
      if (peerProgress > canonicalProgress) {
        canonical = peer
        canonicalProgress = peerProgress
      }
    }
    if (forward < bestDistance) {
      best = canonical
      bestDistance = forward
    }
  }
  for (var index = 0; index < directions.length; index++) {
    var direction = directions[index]
    consider({ x: current.x + direction.x, y: current.y + direction.y })
  }
  if (best) return best

  for (var diagonalIndex = 0; diagonalIndex < diagonals.length; diagonalIndex++) {
    var diagonal = diagonals[diagonalIndex]
    var bridge = { x: current.x + diagonal.x, y: current.y + diagonal.y }
    if (!isNavigableBoundaryCell(board, bridge.x, bridge.y) ||
        !samePoint(boundaryContourAnchor(board, bridge), currentAnchor)) continue
    for (var bridgeDirectionIndex = 0;
        bridgeDirectionIndex < directions.length; bridgeDirectionIndex++) {
      var bridgeDirection = directions[bridgeDirectionIndex]
      consider({ x: bridge.x + bridgeDirection.x, y: bridge.y + bridgeDirection.y })
    }
  }
  return best
}

function pressSpace(board) {
  if (board.mode === "retracting") {
    board.mode = "drawing"
  }
  return board.mode
}

function releaseSpace(board) {
  if (board.mode === "drawing") {
    var hasDrawMotion = board.motion && board.motion.kind === "draw"
    board.mode = board.trail.length > 0 || hasDrawMotion ? "retracting" : "boundary"
  }
  return board.mode
}

function advanceRetraction(board, normalDistance) {
  if (board.mode !== "retracting") return { moved: false, returned: false }
  var remaining = Math.max(0, normalDistance) * 1.5
  var moved = false
  var returned = false
  while (remaining > 0 && board.mode === "retracting") {
    if (board.motion && board.motion.kind === "draw") {
      var reverseAmount = Math.min(remaining, board.motion.t)
      board.motion.t = clamp01(board.motion.t - reverseAmount)
      remaining -= reverseAmount
      moved = moved || reverseAmount > 0
      if (board.motion.t > 0) break
      board.motion = null
      continue
    }
    if (!board.motion) {
      if (board.trail.length === 0) {
        board.player = { x: board.origin.x, y: board.origin.y }
        board.mode = "boundary"
        board.lastDirection = { x: 0, y: 0 }
        returned = true
        break
      }
      var survivingTail = board.trail.length > 1
        ? board.trail[board.trail.length - 2] : board.origin
      board.motion = {
        kind: "backtrack",
        from: { x: board.player.x, y: board.player.y },
        to: { x: survivingTail.x, y: survivingTail.y },
        t: 0
      }
    }
    var forwardAmount = Math.min(remaining, 1 - board.motion.t)
    board.motion.t = clamp01(board.motion.t + forwardAmount)
    remaining -= forwardAmount
    moved = moved || forwardAmount > 0
    if (board.motion.t < 1) break
    var removed = board.trail.pop()
    setCell(board, removed.x, removed.y, UNCLAIMED)
    board.player = { x: board.motion.to.x, y: board.motion.to.y }
    board.motion = null
  }
  if (board.mode === "retracting" && board.trail.length === 0 && !board.motion) {
    board.player = { x: board.origin.x, y: board.origin.y }
    board.mode = "boundary"
    board.lastDirection = { x: 0, y: 0 }
    returned = true
  }
  return { moved: moved, returned: returned }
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
    var boundaryTarget = boundaryTravelTarget(board, dx, dy)
    if (boundaryTarget) {
      board.motion = {
        kind: "boundary", from: { x: board.player.x, y: board.player.y },
        to: { x: boundaryTarget.x, y: boundaryTarget.y }, t: 0
      }
      return ""
    }
    if (targetCell === CLAIMED)
      return isBoundaryCell(board, targetX, targetY)
        ? "ambiguous-boundary" : "claimed-interior"
    if (targetCell !== UNCLAIMED) return "self-cross"
    if (!drawIntent) return "unclaimed"
    board.origin = { x: board.player.x, y: board.player.y }
    board.lastDirection = { x: 0, y: 0 }
    board.lastBoundaryMotion = null
    board.mode = "drawing"
    board.motion = {
      kind: "draw", from: { x: board.player.x, y: board.player.y },
      to: { x: targetX, y: targetY }, t: 0
    }
    return ""
  }

  if (board.mode !== "drawing")
    return "not-moving"

  if (board.lastDirection.x === -dx && board.lastDirection.y === -dy)
    return "direct-reverse"
  if (targetCell === TRAIL)
    return "self-cross"
  if (targetCell === CLAIMED && board.trail.length === 0)
    return "claimed"
  board.motion = {
    kind: "draw", from: { x: board.player.x, y: board.player.y },
    to: { x: targetX, y: targetY }, t: 0
  }
  return ""
}

function commitForwardMotion(board) {
  var motion = board.motion
  board.player = { x: motion.to.x, y: motion.to.y }
  board.motion = null
  if (motion.kind === "boundary") {
    board.lastBoundaryMotion = {
      from: { x: motion.from.x, y: motion.from.y },
      to: { x: motion.to.x, y: motion.to.y }
    }
    return movementResult(true, false, "boundary")
  }
  var dx = motion.to.x - motion.from.x
  var dy = motion.to.y - motion.from.y
  board.lastDirection = { x: dx, y: dy }
  if (cellAt(board, motion.to.x, motion.to.y) === CLAIMED) {
    board.mode = "boundary"
    return movementResult(true, true, "closed")
  }
  board.trail.push({ x: motion.to.x, y: motion.to.y })
  setCell(board, motion.to.x, motion.to.y, TRAIL)
  return movementResult(true, false, "drawing")
}

function advancePlayer(board, dx, dy, normalDistance, drawIntent) {
  if (board.mode === "retracting") {
    var retraction = advanceRetraction(board, normalDistance)
    return movementResult(retraction.moved, false, retraction.returned ? "returned" : "retracting")
  }
  var remaining = Math.max(0, normalDistance)
  var moved = false
  var lastReason = ""
  while (remaining > 0) {
    if (board.motion && board.motion.kind === "backtrack") {
      var outwardAmount = Math.min(remaining, board.motion.t)
      board.motion.t = clamp01(board.motion.t - outwardAmount)
      remaining -= outwardAmount
      moved = moved || outwardAmount > 0
      if (board.motion.t > 0) break
      board.motion = null
      continue
    }
    if (!board.motion) {
      var blockedReason = startForwardMotion(board, dx, dy, drawIntent)
      if (blockedReason) return movementResult(moved, false, blockedReason)
    }
    var amount = Math.min(remaining, 1 - board.motion.t)
    board.motion.t = clamp01(board.motion.t + amount)
    remaining -= amount
    moved = moved || amount > 0
    if (board.motion.t < 1) break
    var result = commitForwardMotion(board)
    lastReason = result.reason
    if (result.closed) return result
  }
  return movementResult(moved, false, lastReason || (moved ? "moving" : ""))
}

function stepPlayer(board, dx, dy, drawIntent) {
  return advancePlayer(board, dx, dy, 1, drawIntent)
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

function resolveClosure(board, boss, minorEnemies) {
  minorEnemies = minorEnemies || []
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

  board.trail = []
  board.mode = "boundary"
  board.motion = null
  board.lastBoundaryMotion = null
  board.lastDirection = { x: 0, y: 0 }
  board.claimedInterior = Math.round(claimedRatio(board) * (board.width - 2) * (board.height - 2))
  if (claimed > 0) board.boundaryPaths = rebuildBoundaryPath(board)
  return { claimed: claimed, ratio: claimedRatio(board), removedEnemies: removedEnemies,
    newlyClaimed: newlyClaimed }
}

function createPrimaryEnemy(x, y, vx, vy, speed) {
  var length = Math.sqrt(vx * vx + vy * vy)
  if (length === 0) { vx = 1; vy = 0; length = 1 }
  return { x: x, y: y, vx: vx / length, vy: vy / length, speed: speed, redirectProgress: 0 }
}

function createSpark(pathIndex, direction, speed) {
  return { path: pathIndex, index: 0, direction: direction < 0 ? -1 : 1, progress: 0, speed: speed }
}

function isBoundaryCell(board, x, y) {
  if (cellAt(board, x, y) !== CLAIMED) return false
  if (x === 0 || y === 0 || x === board.width - 1 || y === board.height - 1)
    return true
  return cellAt(board, x + 1, y) === UNCLAIMED || cellAt(board, x - 1, y) === UNCLAIMED ||
         cellAt(board, x, y + 1) === UNCLAIMED || cellAt(board, x, y - 1) === UNCLAIMED
}

function rebuildBoundaryPath(board) {
  var hasInteriorClaimed = false
  for (var interiorY = 1; interiorY < board.height - 1 && !hasInteriorClaimed; interiorY++)
    for (var interiorX = 1; interiorX < board.width - 1; interiorX++)
      if (cellAt(board, interiorX, interiorY) === CLAIMED) {
        hasInteriorClaimed = true
        break
      }
  if (!hasInteriorClaimed) {
    var perimeter = []
    for (var topX = 0; topX < board.width; topX++) perimeter.push({ x: topX, y: 0 })
    for (var rightY = 1; rightY < board.height; rightY++)
      perimeter.push({ x: board.width - 1, y: rightY })
    for (var bottomX = board.width - 2; bottomX >= 0; bottomX--)
      perimeter.push({ x: bottomX, y: board.height - 1 })
    for (var leftY = board.height - 2; leftY > 0; leftY--)
      perimeter.push({ x: 0, y: leftY })
    board.boundaryPaths = [perimeter]
    return board.boundaryPaths
  }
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
  if (x === board.player.x && y === board.player.y) return "primary-player"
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
