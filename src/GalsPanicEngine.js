.pragma library
.import "BoardEngine.js" as BoardEngine

function nextSeed(seed) {
  return (seed * 1664525 + 1013904223) >>> 0
}

function profileSeed(board, profile, seedSalt) {
  var seed = ((board.width << 16) ^ board.height ^ 0x9e3779b9) >>> 0
  var text = String(profile || "")
  for (var index = 0; index < text.length; index++)
    seed = (Math.imul(seed ^ text.charCodeAt(index), 16777619)) >>> 0
  var salt = (Number(seedSalt) || 0) >>> 0
  seed = Math.imul(seed ^ salt, 2246822519) >>> 0
  seed = nextSeed(seed)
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

function createStage(board, round, seedSalt) {
  var seed = profileSeed(board, round.bossProfile, seedSalt)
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
    telegraphTarget: null,
    telegraphKind: "",
    minorCap: round.minorEnemies + 2,
    minorSpeed: round.minorSpeed,
    redirectRate: Math.max(0, Number(round.redirectRate) || 0),
    pursuitStrength: Math.max(0, Number(round.trailBias) || 0),
    profile: round.bossProfile,
    attackIntervalMs: round.attackIntervalMs,
    itemIntervalMs: round.itemIntervalMs
  }
}

function consumeImmediateAttack(stage) {
  stage.projectiles.splice(0, stage.projectiles.length)
  stage.telegraphTarget = null
  stage.telegraphKind = ""
  stage.attackElapsedMs = 0
}

function normalize(x, y) {
  var length = Math.sqrt(x * x + y * y)
  return length > 0 ? { x: x / length, y: y / length } : { x: -1, y: 0 }
}

function rotated(direction, radians) {
  var cosine = Math.cos(radians)
  var sine = Math.sin(radians)
  return {
    x: direction.x * cosine - direction.y * sine,
    y: direction.x * sine + direction.y * cosine
  }
}

function projectile(kind, boss, direction, speed, ttlMs, turnRate, radius) {
  return {
    kind: kind,
    x: boss.x,
    y: boss.y,
    vx: direction.x,
    vy: direction.y,
    speed: speed,
    ttlMs: ttlMs,
    turnRate: turnRate || 0,
    radius: radius || 0
  }
}

function aimFrom(boss, target) {
  return normalize(target.x - boss.x, target.y - boss.y)
}

function emitAimed(stage, target, speed, ttlMs, turnRate, kind) {
  stage.projectiles.push(projectile(kind || "aimed", stage.boss,
    aimFrom(stage.boss, target), speed, ttlMs, turnRate || 0, 0))
  return 1
}

function emitSpread(stage, target) {
  var aim = aimFrom(stage.boss, target)
  var angle = 12 * Math.PI / 180
  stage.projectiles.push(projectile("spread", stage.boss, rotated(aim, -angle), 8.5, 6000, 0, 0))
  stage.projectiles.push(projectile("spread", stage.boss, rotated(aim, angle), 8.5, 6000, 0, 0))
  return 2
}

function emitDirections(stage, directions, speed, ttlMs, kind) {
  for (var index = 0; index < directions.length; index++)
    stage.projectiles.push(projectile(kind, stage.boss, directions[index], speed, ttlMs, 0, 0))
  return directions.length
}

function emitCross(stage) {
  return emitDirections(stage, [
    { x: 1, y: 0 }, { x: -1, y: 0 }, { x: 0, y: 1 }, { x: 0, y: -1 }
  ], 8, 6500, "cross")
}

function emitX(stage) {
  var diagonalValue = Math.SQRT1_2
  return emitDirections(stage, [
    { x: diagonalValue, y: diagonalValue }, { x: diagonalValue, y: -diagonalValue },
    { x: -diagonalValue, y: diagonalValue }, { x: -diagonalValue, y: -diagonalValue }
  ], 8.5, 6500, "x")
}

function spawnMinor(board, stage) {
  if (stage.minors.length >= stage.minorCap) return
  var seed = nextSeed(stage.boss.seed + stage.attackSequence + stage.minors.length + 1)
  stage.minors.push(createEnemy("minor", board, stage.boss.x + 2, stage.boss.y + 2,
    stage.minorSpeed, seed, stage.minors.length + stage.attackSequence + 1))
}

function attackKind(profile, sequence) {
  if (profile === "aimed" || profile === "spawn-aimed") return "aimed"
  if (profile === "spread") return "spread"
  if (profile === "cross") return "cross"
  if (profile === "homing") return "homing"
  if (profile === "slow-field") return "slow-field"
  if (profile === "spread-slow") return sequence % 2 === 0 ? "spread" : "slow-field"
  if (profile === "x-burst") return "x"
  if (profile === "cross-aimed") return sequence % 2 === 0 ? "cross" : "aimed"
  if (profile === "x-homing") return sequence % 2 === 0 ? "x" : "homing"
  if (profile === "rotation") {
    var kinds = ["aimed", "spread", "cross", "x", "homing"]
    return kinds[sequence % kinds.length]
  }
  return ""
}

function emitAttack(board, stage, target) {
  if (!stage.boss) return 0
  var sequence = stage.attackSequence++
  var profile = stage.profile
  var kind = attackKind(profile, sequence)
  if (profile === "spawn-aimed") spawnMinor(board, stage)
  if (kind === "aimed") return emitAimed(stage, target, 9, 6000, 0, "aimed")
  if (kind === "spread") return emitSpread(stage, target)
  if (kind === "cross") return emitCross(stage)
  if (kind === "homing") return emitAimed(stage, target, 7.5, 7000, 0.65, "homing")
  if (kind === "slow-field") {
    stage.projectiles.push(projectile("slow-field", stage.boss,
      aimFrom(stage.boss, target), 5, 3500, 0, 2.5))
    return 1
  }
  if (kind === "x") return emitX(stage)
  return 0
}

function updateAttack(board, stage, previousElapsed, playerPosition) {
  var emitted = 0
  var telegraphed = false
  if (!stage.boss) {
    stage.telegraphTarget = null
    stage.telegraphKind = ""
    return { emitted: emitted, telegraphed: telegraphed }
  }
  var telegraphAt = Math.max(0, stage.attackIntervalMs - 650)
  if (!stage.telegraphTarget && previousElapsed <= telegraphAt && stage.attackElapsedMs >= telegraphAt) {
    stage.telegraphTarget = { x: playerPosition.x, y: playerPosition.y }
    stage.telegraphKind = attackKind(stage.profile, stage.attackSequence)
    telegraphed = true
  }
  while (stage.attackElapsedMs >= stage.attackIntervalMs) {
    var target = stage.telegraphTarget || { x: playerPosition.x, y: playerPosition.y }
    emitted += emitAttack(board, stage, target)
    stage.attackElapsedMs -= stage.attackIntervalMs
    stage.telegraphTarget = null
    stage.telegraphKind = ""
    if (stage.attackElapsedMs >= telegraphAt) {
      stage.telegraphTarget = { x: playerPosition.x, y: playerPosition.y }
      stage.telegraphKind = attackKind(stage.profile, stage.attackSequence)
      telegraphed = true
    }
  }
  return { emitted: emitted, telegraphed: telegraphed }
}

function spawnItem(board, stage) {
  var kinds = ["time", "enemy-slow", "enemy-freeze", "player-speed"]
  var sequence = stage.itemSequence++
  var position = openCell(board,
    2 + (sequence * 11) % Math.max(1, board.width - 4),
    2 + (sequence * 7) % Math.max(1, board.height - 4), sequence + 3)
  stage.item = { kind: kinds[sequence % kinds.length], x: position.x, y: position.y }
}

function updateItems(board, stage) {
  while (stage.itemElapsedMs >= stage.itemIntervalMs) {
    stage.itemElapsedMs -= stage.itemIntervalMs
    spawnItem(board, stage)
  }
}

function turnToward(projectileValue, target, stepMs) {
  if (!projectileValue.turnRate) return
  var desired = Math.atan2(target.y - projectileValue.y, target.x - projectileValue.x)
  var current = Math.atan2(projectileValue.vy, projectileValue.vx)
  var delta = desired - current
  while (delta > Math.PI) delta -= Math.PI * 2
  while (delta < -Math.PI) delta += Math.PI * 2
  var cap = projectileValue.turnRate * stepMs / 1000
  var angle = current + Math.max(-cap, Math.min(cap, delta))
  projectileValue.vx = Math.cos(angle)
  projectileValue.vy = Math.sin(angle)
}

function pointToSegmentSquared(point, segment) {
  var dx = segment.x2 - segment.x1
  var dy = segment.y2 - segment.y1
  var lengthSquared = dx * dx + dy * dy
  if (lengthSquared <= 0.000000000001) {
    var zeroDx = point.x - segment.x1
    var zeroDy = point.y - segment.y1
    return zeroDx * zeroDx + zeroDy * zeroDy
  }
  var offset = ((point.x - segment.x1) * dx
              + (point.y - segment.y1) * dy) / lengthSquared
  offset = Math.max(0, Math.min(1, offset))
  var nearestX = segment.x1 + dx * offset
  var nearestY = segment.y1 + dy * offset
  var pointDx = point.x - nearestX
  var pointDy = point.y - nearestY
  return pointDx * pointDx + pointDy * pointDy
}

function touchesActiveTrail(segments, point) {
  for (var index = 0; index < segments.length; index++)
    if (pointToSegmentSquared(point, segments[index]) <= 0.25)
      return true
  return false
}

function projectileContact(board, trailContactSegments, projectileValue,
                           playerPosition, ignoreDirectPlayerContact) {
  if (projectileValue.kind === "slow-field") {
    var dx = projectileValue.x - playerPosition.x
    var dy = projectileValue.y - playerPosition.y
    return dx * dx + dy * dy <= projectileValue.radius * projectileValue.radius
      ? "player-slow" : ""
  }
  if (BoardEngine.cellAt(board, Math.round(projectileValue.x), Math.round(projectileValue.y)) === BoardEngine.TRAIL)
    return "projectile-trail"
  if (touchesActiveTrail(trailContactSegments, projectileValue))
    return "projectile-trail"
  if (ignoreDirectPlayerContact) return ""
  var playerDx = projectileValue.x - playerPosition.x
  var playerDy = projectileValue.y - playerPosition.y
  return playerDx * playerDx + playerDy * playerDy <= 0.25 ? "projectile-player" : ""
}

function advanceProjectiles(board, trailContactSegments, stage, dtMs,
                            playerPosition, ignoreDirectPlayerContact) {
  var reason = ""
  var status = ""
  var index = 0
  while (index < stage.projectiles.length) {
    var shot = stage.projectiles[index]
    var activeMs = Math.min(dtMs, Math.max(0, shot.ttlMs))
    var distance = Math.max(0, shot.speed * activeMs / 1000)
    var steps = Math.max(1, Math.ceil(distance / 0.25))
    var stepDistance = distance / steps
    var stepMs = activeMs / steps
    var remove = activeMs <= 0
    for (var step = 0; step < steps && !remove; step++) {
      var contact = projectileContact(board, trailContactSegments, shot,
        playerPosition,
        ignoreDirectPlayerContact)
      if (contact) {
        if (contact === "player-slow") status = contact
        else reason = contact
        remove = true
        break
      }
      turnToward(shot, playerPosition, stepMs)
      shot.x += shot.vx * stepDistance
      shot.y += shot.vy * stepDistance
      contact = projectileContact(board, trailContactSegments, shot,
        playerPosition,
        ignoreDirectPlayerContact)
      if (contact) {
        if (contact === "player-slow") status = contact
        else reason = contact
        remove = true
      }
    }
    shot.ttlMs -= dtMs
    if (shot.ttlMs <= 0 || shot.x < 0 || shot.y < 0 ||
        shot.x >= board.width || shot.y >= board.height) remove = true
    if (remove) stage.projectiles.splice(index, 1)
    else index++
    if (reason) break
  }
  if (status === "player-slow") stage.effects.playerSlowMs = 2500
  return { reason: reason, status: status }
}

function resolveCapture(stage, newlyClaimed, width) {
  var removedMinors = []
  var index = 0
  while (index < stage.minors.length) {
    var minor = stage.minors[index]
    if (newlyClaimed[Math.round(minor.y) * width + Math.round(minor.x)]) {
      removedMinors.push(minor)
      stage.minors.splice(index, 1)
    } else index++
  }
  var itemEffect = ""
  if (stage.item && newlyClaimed[stage.item.y * width + stage.item.x]) {
    itemEffect = stage.item.kind
    if (itemEffect === "enemy-slow") stage.effects.enemySlowMs = 5000
    else if (itemEffect === "enemy-freeze") stage.effects.enemyFreezeMs = 5000
    else if (itemEffect === "player-speed") stage.effects.playerSpeedMs = 4000
    stage.item = null
  }
  return { removedMinors: removedMinors, itemEffect: itemEffect }
}

function collisionReason(board, trailContactSegments, enemy, playerPosition,
                         ignoreDirectPlayerContact) {
  var x = Math.round(enemy.x)
  var y = Math.round(enemy.y)
  if (BoardEngine.cellAt(board, x, y) === BoardEngine.TRAIL)
    return enemy.kind + "-trail"
  if (touchesActiveTrail(trailContactSegments, enemy))
    return enemy.kind + "-trail"
  if (playerPosition && !ignoreDirectPlayerContact) {
    var playerDx = enemy.x - playerPosition.x
    var playerDy = enemy.y - playerPosition.y
    if (playerDx * playerDx + playerDy * playerDy <= 0.25)
      return enemy.kind + "-player"
  }
  return ""
}

function steerToward(enemy, target, pursuitStrength, dtMs) {
  if (!target || pursuitStrength <= 0 || dtMs <= 0) return
  var desired = normalize(target.x - enemy.x, target.y - enemy.y)
  var responseRate = 0.8 + pursuitStrength * 6
  var blend = 1 - Math.exp(-responseRate * dtMs / 1000)
  var direction = normalize(
    enemy.vx * (1 - blend) + desired.x * blend,
    enemy.vy * (1 - blend) + desired.y * blend)
  enemy.vx = direction.x
  enemy.vy = direction.y
}

function redirect(enemy, target, pursuitStrength) {
  var direction = diagonal(enemy.seed)
  enemy.seed = direction.seed
  if (target && pursuitStrength > 0) {
    var desired = normalize(target.x - enemy.x, target.y - enemy.y)
    var pursuitWeight = Math.min(0.7, 0.18 + pursuitStrength * 1.4)
    direction = normalize(
      direction.x * (1 - pursuitWeight) + desired.x * pursuitWeight,
      direction.y * (1 - pursuitWeight) + desired.y * pursuitWeight)
  }
  enemy.vx = direction.x
  enemy.vy = direction.y
  enemy.redirectMs += 700 + enemy.seed % 1000
}

function predictedPlayerTarget(board, playerPosition, options) {
  if (!playerPosition) return null
  var direction = options && options.playerDirection
    ? normalize(Number(options.playerDirection.x) || 0,
      Number(options.playerDirection.y) || 0)
    : { x: 0, y: 0 }
  var hasDirection = options && options.playerDirection
    && (Number(options.playerDirection.x) || Number(options.playerDirection.y))
  var lead = hasDirection ? (options.playerDrawing ? 2.5 : 1.25) : 0
  return {
    x: Math.max(1, Math.min(board.width - 2,
      playerPosition.x + direction.x * lead)),
    y: Math.max(1, Math.min(board.height - 2,
      playerPosition.y + direction.y * lead))
  }
}

function advanceEnemy(board, trailContactSegments, enemy, dtMs,
                      playerPosition, speedMultiplier,
                      ignoreDirectPlayerContact, steeringTarget,
                      pursuitStrength, redirectRate) {
  var distance = Math.max(0, enemy.speed * speedMultiplier * dtMs / 1000)
  var steps = Math.max(1, Math.ceil(distance / 0.25))
  var stepDistance = distance / steps
  var stepMs = dtMs / steps
  for (var step = 0; step < steps; step++) {
    var reason = collisionReason(board, trailContactSegments, enemy,
      playerPosition,
      ignoreDirectPlayerContact)
    if (reason) return reason
    enemy.redirectMs -= stepMs * (1 + redirectRate * 2)
    while (enemy.redirectMs <= 0)
      redirect(enemy, steeringTarget, pursuitStrength)
    steerToward(enemy, steeringTarget, pursuitStrength, stepMs)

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
    reason = collisionReason(board, trailContactSegments, enemy,
      playerPosition,
      ignoreDirectPlayerContact)
    if (reason) return reason
  }
  return ""
}

function advance(board, stage, dtMs, playerPosition, options) {
  dtMs = Math.max(0, Number(dtMs) || 0)
  var ignoreDirectPlayerContact = options
    && options.ignoreDirectPlayerContact === true
  var effects = stage.effects
  var trailContactSegments = BoardEngine.activeTrailContactSegments(board)
  var steeringTarget = predictedPlayerTarget(board, playerPosition, options)
  var previousAttackElapsed = stage.attackElapsedMs
  stage.attackElapsedMs += dtMs
  stage.itemElapsedMs += dtMs

  var pressureMultiplier = options && isFinite(options.pressureMultiplier)
    ? Math.max(0, Math.min(1.35, Number(options.pressureMultiplier))) : 1
  var effectMultiplier = effects.enemyFreezeMs > 0 ? 0
    : (effects.enemySlowMs > 0 ? 0.60 : 1)
  var speedMultiplier = pressureMultiplier * effectMultiplier
  var redirectRate = Math.max(0, Number(stage.redirectRate) || 0)
  var pursuitStrength = Math.max(0, Number(stage.pursuitStrength) || 0)
  var reason = stage.boss
    ? advanceEnemy(board, trailContactSegments, stage.boss, dtMs,
      playerPosition, speedMultiplier, ignoreDirectPlayerContact,
      steeringTarget, pursuitStrength, redirectRate) : ""
  for (var index = 0; !reason && index < stage.minors.length; index++)
    reason = advanceEnemy(board, trailContactSegments, stage.minors[index],
      dtMs, playerPosition, speedMultiplier, ignoreDirectPlayerContact,
      steeringTarget, pursuitStrength * 1.15, redirectRate)
  var projectileResult = reason ? { reason: "", status: "" }
    : advanceProjectiles(board, trailContactSegments, stage, dtMs,
      playerPosition,
      ignoreDirectPlayerContact)
  if (!reason) reason = projectileResult.reason
  var attackResult = updateAttack(board, stage, previousAttackElapsed, playerPosition)
  updateItems(board, stage)
  effects.enemySlowMs = Math.max(0, effects.enemySlowMs - dtMs)
  effects.enemyFreezeMs = Math.max(0, effects.enemyFreezeMs - dtMs)
  effects.playerSpeedMs = Math.max(0, effects.playerSpeedMs - dtMs)
  if (projectileResult.status !== "player-slow")
    effects.playerSlowMs = Math.max(0, effects.playerSlowMs - dtMs)
  return {
    hit: reason.length > 0,
    reason: reason,
    emitted: attackResult.emitted,
    telegraphed: attackResult.telegraphed,
    sound: reason ? "hit" : "",
    status: reason ? "hit" : (projectileResult.status || "running")
  }
}
