.pragma library
.import "BoardEngine.js" as BoardEngine

function nextSeed(seed) {
  return (seed * 1664525 + 1013904223) >>> 0
}

function profileSeed(board, profile) {
  var seed = ((board.width << 16) ^ board.height ^ 0x9e3779b9) >>> 0
  var text = String(profile || "")
  for (var index = 0; index < text.length; index++)
    seed = (Math.imul(seed ^ text.charCodeAt(index), 16777619)) >>> 0
  return seed || 1
}

function diagonal(seed) {
  seed = nextSeed(seed)
  var x = seed & 1 ? 0.8 : -0.8
  var y = seed & 2 ? 0.6 : -0.6
  return { x: x, y: y, seed: seed }
}

function openCell(board, preferredX, preferredY, offset) {
  var interiorWidth = board.width - 2
  var interiorHeight = board.height - 2
  var startX = Math.max(1, Math.min(board.width - 2, Math.round(preferredX)))
  var startY = Math.max(1, Math.min(board.height - 2, Math.round(preferredY)))
  var total = interiorWidth * interiorHeight
  var start = (startY - 1) * interiorWidth + startX - 1
  for (var step = 0; step < total; step++) {
    var index = (start + step * 17 + offset) % total
    var x = index % interiorWidth + 1
    var y = Math.floor(index / interiorWidth) + 1
    if (BoardEngine.cellAt(board, x, y) === BoardEngine.UNCLAIMED)
      return { x: x, y: y }
  }
  return { x: startX, y: startY }
}

function createEnemy(kind, board, x, y, speed, seed, offset) {
  var position = openCell(board, x, y, offset)
  var direction = diagonal(seed)
  return {
    kind: kind,
    x: position.x,
    y: position.y,
    vx: direction.x,
    vy: direction.y,
    speed: speed,
    redirectMs: 900 + direction.seed % 1100,
    seed: direction.seed
  }
}

function createStage(board, round) {
  var seed = profileSeed(board, round.bossProfile)
  var boss = createEnemy("boss", board, board.width * 0.64, board.height * 0.5,
    round.bossSpeed, seed, 0)
  var minors = []
  for (var index = 0; index < round.minorEnemies; index++) {
    seed = nextSeed(boss.seed + index + 1)
    minors.push(createEnemy("minor", board,
      board.width * (0.25 + (index % 3) * 0.18),
      board.height * (0.3 + (index % 2) * 0.4),
      round.minorSpeed, seed, index + 1))
  }
  return {
    boss: boss,
    minors: minors,
    projectiles: [],
    item: null,
    effects: { enemySlowMs: 0, enemyFreezeMs: 0, playerSpeedMs: 0, playerSlowMs: 0 },
    attackElapsedMs: 0,
    itemElapsedMs: 0,
    itemSequence: 0,
    attackSequence: 0,
    minorCap: round.minorEnemies + 2,
    profile: round.bossProfile,
    attackIntervalMs: round.attackIntervalMs,
    itemIntervalMs: round.itemIntervalMs
  }
}

function collisionReason(board, enemy, playerPosition) {
  var x = Math.round(enemy.x)
  var y = Math.round(enemy.y)
  if (BoardEngine.cellAt(board, x, y) === BoardEngine.TRAIL)
    return enemy.kind + "-trail"
  if (playerPosition && x === Math.round(playerPosition.x) && y === Math.round(playerPosition.y))
    return enemy.kind + "-player"
  return ""
}

function redirect(enemy) {
  var direction = diagonal(enemy.seed)
  enemy.seed = direction.seed
  enemy.vx = direction.x
  enemy.vy = direction.y
  enemy.redirectMs += 700 + enemy.seed % 1000
}

function advanceEnemy(board, enemy, dtMs, playerPosition, speedMultiplier) {
  var distance = Math.max(0, enemy.speed * speedMultiplier * dtMs / 1000)
  var steps = Math.max(1, Math.ceil(distance / 0.25))
  var stepDistance = distance / steps
  var stepMs = dtMs / steps
  for (var step = 0; step < steps; step++) {
    var reason = collisionReason(board, enemy, playerPosition)
    if (reason) return reason
    enemy.redirectMs -= stepMs
    while (enemy.redirectMs <= 0) redirect(enemy)

    var nextX = enemy.x + enemy.vx * stepDistance
    var nextY = enemy.y + enemy.vy * stepDistance
    var xCell = BoardEngine.cellAt(board, Math.round(nextX), Math.round(enemy.y))
    var yCell = BoardEngine.cellAt(board, Math.round(enemy.x), Math.round(nextY))
    var nextCell = BoardEngine.cellAt(board, Math.round(nextX), Math.round(nextY))
    if (xCell === BoardEngine.TRAIL || yCell === BoardEngine.TRAIL || nextCell === BoardEngine.TRAIL)
      return enemy.kind + "-trail"

    var blockedX = xCell !== BoardEngine.UNCLAIMED
    var blockedY = yCell !== BoardEngine.UNCLAIMED
    if (nextCell !== BoardEngine.UNCLAIMED && !blockedX && !blockedY) {
      blockedX = true
      blockedY = true
    }
    if (blockedX) enemy.vx = -enemy.vx
    if (blockedY) enemy.vy = -enemy.vy
    if (blockedX || blockedY) {
      nextX = enemy.x + enemy.vx * stepDistance
      nextY = enemy.y + enemy.vy * stepDistance
      nextCell = BoardEngine.cellAt(board, Math.round(nextX), Math.round(nextY))
      if (nextCell === BoardEngine.TRAIL) return enemy.kind + "-trail"
      if (nextCell !== BoardEngine.UNCLAIMED) continue
    }
    enemy.x = nextX
    enemy.y = nextY
    reason = collisionReason(board, enemy, playerPosition)
    if (reason) return reason
  }
  return ""
}

function advance(board, stage, dtMs, playerPosition) {
  dtMs = Math.max(0, Number(dtMs) || 0)
  var effects = stage.effects
  effects.enemySlowMs = Math.max(0, effects.enemySlowMs - dtMs)
  effects.enemyFreezeMs = Math.max(0, effects.enemyFreezeMs - dtMs)
  effects.playerSpeedMs = Math.max(0, effects.playerSpeedMs - dtMs)
  effects.playerSlowMs = Math.max(0, effects.playerSlowMs - dtMs)
  stage.attackElapsedMs += dtMs
  stage.itemElapsedMs += dtMs

  var speedMultiplier = effects.enemyFreezeMs > 0 ? 0 : (effects.enemySlowMs > 0 ? 0.5 : 1)
  var reason = stage.boss
    ? advanceEnemy(board, stage.boss, dtMs, playerPosition, speedMultiplier) : ""
  for (var index = 0; !reason && index < stage.minors.length; index++)
    reason = advanceEnemy(board, stage.minors[index], dtMs, playerPosition, speedMultiplier)
  return {
    hit: reason.length > 0,
    reason: reason,
    emitted: [],
    sound: reason ? "hit" : "",
    status: reason ? "hit" : "running"
  }
}
