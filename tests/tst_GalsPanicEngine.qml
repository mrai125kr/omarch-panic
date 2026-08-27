import QtQuick
import QtTest
import "../src/BoardEngine.js" as BoardEngine
import "../src/GalsPanicEngine.js" as GalsPanicEngine

TestCase {
  name: "GalsPanicEngine"

  function roundFixture(profile) {
    return { minorEnemies: 2, bossProfile: profile, bossSpeed: 7,
      minorSpeed: 8, attackIntervalMs: 3000, itemIntervalMs: 15000,
      redirectRate: 0.16, trailBias: 0.08 }
  }

  function test_stage_contains_one_boss_and_diagonal_minors() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    verify(stage.boss !== null)
    compare(stage.minors.length, 2)
    verify(Math.abs(stage.boss.vx) > 0.1 && Math.abs(stage.boss.vy) > 0.1)
    for (let index = 0; index < stage.minors.length; index++)
      verify(Math.abs(stage.minors[index].vx) > 0.1 && Math.abs(stage.minors[index].vy) > 0.1)
  }

  function test_large_step_cannot_cross_claimed_or_trail_cells() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    for (let y = 1; y < 23; y++) BoardEngine.setCellForTest(board, 20, y, BoardEngine.CLAIMED)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    stage.boss.x = 18; stage.boss.y = 12; stage.boss.vx = 0.8; stage.boss.vy = 0.6
    GalsPanicEngine.advance(board, stage, 2000, { x: 0, y: 12 })
    verify(stage.boss.x < 20)
    compare(BoardEngine.cellAt(board, Math.round(stage.boss.x), Math.round(stage.boss.y)), BoardEngine.UNCLAIMED)
  }

  function test_trail_contact_hits_before_enemy_reflects() {
    const board = BoardEngine.createBoard(20, 12, 0, 6)
    BoardEngine.setCellForTest(board, 10, 6, BoardEngine.TRAIL)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    stage.boss.x = 9; stage.boss.y = 6; stage.boss.vx = 1; stage.boss.vy = 0.2
    const result = GalsPanicEngine.advance(board, stage, 500, { x: 0, y: 6 })
    verify(result.hit)
    compare(result.reason, "boss-trail")
  }

  function test_enemy_near_geometric_player_hits_across_rounding_boundary() {
    const board = BoardEngine.createBoard(20, 12, 0, 6)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    stage.minors = []; stage.projectiles = []
    stage.boss.x = 10.49; stage.boss.y = 6.49; stage.boss.speed = 0

    const result = GalsPanicEngine.advance(board, stage, 1,
      { x: 10.51, y: 6.51 })

    verify(result.hit)
    compare(result.reason, "boss-player")
  }

  function test_enemy_far_from_geometric_player_does_not_hit_in_same_cell() {
    const board = BoardEngine.createBoard(20, 12, 0, 6)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    stage.minors = []; stage.projectiles = []
    stage.boss.x = 10.01; stage.boss.y = 6.01; stage.boss.speed = 0

    const result = GalsPanicEngine.advance(board, stage, 1,
      { x: 10.49, y: 6.49 })

    verify(!result.hit)
    compare(result.reason, "")
  }

  function test_ignored_direct_contacts_keep_hazard_simulation_running() {
    const board = BoardEngine.createBoard(20, 12, 0, 6)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    const player = { x: 10, y: 6 }
    stage.minors = []
    stage.boss.x = 10.49; stage.boss.y = 6
    stage.boss.vx = 1; stage.boss.vy = 0
    stage.boss.speed = 2; stage.boss.redirectMs = 100000
    stage.projectiles = [
      { kind: "projectile", x: 10, y: 6, vx: 1, vy: 0,
        speed: 2, ttlMs: 1000, turnRate: 0 },
      { kind: "projectile", x: 15, y: 6, vx: 1, vy: 0,
        speed: 0, ttlMs: 50, turnRate: 0 }
    ]
    stage.attackElapsedMs = stage.attackIntervalMs - 700

    const result = GalsPanicEngine.advance(board, stage, 100, player,
      { ignoreDirectPlayerContact: true })

    verify(!result.hit)
    verify(stage.boss.x > 10.49)
    compare(stage.projectiles.length, 1)
    verify(stage.projectiles[0].x > 10)
    compare(stage.telegraphTarget.x, player.x)
    compare(stage.telegraphTarget.y, player.y)
  }

  function test_same_round_seed_replays_same_motion() {
    const boardA = BoardEngine.createBoard(40, 24, 0, 12)
    const boardB = BoardEngine.createBoard(40, 24, 0, 12)
    const stageA = GalsPanicEngine.createStage(boardA, roundFixture("cross"))
    const stageB = GalsPanicEngine.createStage(boardB, roundFixture("cross"))
    GalsPanicEngine.advance(boardA, stageA, 1750, { x: 0, y: 12 })
    GalsPanicEngine.advance(boardB, stageB, 1750, { x: 0, y: 12 })
    compare(JSON.stringify(stageA), JSON.stringify(stageB))
  }

  function test_seed_salt_changes_retry_trajectory_but_remains_deterministic() {
    const boardA = BoardEngine.createBoard(40, 24, 0, 12)
    const boardB = BoardEngine.createBoard(40, 24, 0, 12)
    const boardC = BoardEngine.createBoard(40, 24, 0, 12)
    const first = GalsPanicEngine.createStage(boardA, roundFixture("cross"), 11)
    const second = GalsPanicEngine.createStage(boardB, roundFixture("cross"), 29)
    const replay = GalsPanicEngine.createStage(boardC, roundFixture("cross"), 11)

    verify(first.boss.seed !== second.boss.seed)
    compare(JSON.stringify(first), JSON.stringify(replay))
  }

  function test_stage_carries_current_round_ai_tuning() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))

    fuzzyCompare(stage.redirectRate, 0.16, 0.000001)
    fuzzyCompare(stage.pursuitStrength, 0.08, 0.000001)
  }

  function test_enemy_steering_changes_with_opposite_player_positions() {
    const boardA = BoardEngine.createBoard(40, 24, 0, 12)
    const boardB = BoardEngine.createBoard(40, 24, 0, 12)
    const left = GalsPanicEngine.createStage(boardA, roundFixture("aimed"), 7)
    const right = GalsPanicEngine.createStage(boardB, roundFixture("aimed"), 7)
    left.minors = []; right.minors = []
    left.projectiles = []; right.projectiles = []
    left.attackIntervalMs = right.attackIntervalMs = 1000000
    left.boss.x = right.boss.x = 20
    left.boss.y = right.boss.y = 12
    left.boss.vx = right.boss.vx = 0
    left.boss.vy = right.boss.vy = -1

    GalsPanicEngine.advance(boardA, left, 500, { x: 2, y: 12 })
    GalsPanicEngine.advance(boardB, right, 500, { x: 37, y: 12 })

    verify(left.boss.vx < -0.05)
    verify(right.boss.vx > 0.05)
    verify(Math.abs(left.boss.x - right.boss.x) > 0.05)
  }

  function test_pressure_multiplier_scales_enemy_motion() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    stage.minors = []; stage.projectiles = []
    stage.attackIntervalMs = 1000000
    stage.pursuitStrength = 0
    stage.boss.x = 20; stage.boss.y = 12
    stage.boss.vx = 1; stage.boss.vy = 0
    stage.boss.redirectMs = 1000000
    const before = stage.boss.x

    GalsPanicEngine.advance(board, stage, 100, { x: 2, y: 12 },
      { pressureMultiplier: 1.35 })

    fuzzyCompare(stage.boss.x - before, stage.boss.speed * 0.1 * 1.35,
      0.000001)
  }

  function test_projectile_load_does_not_change_enemy_simulation_speed() {
    const boardA = BoardEngine.createBoard(40, 24, 0, 12)
    const boardB = BoardEngine.createBoard(40, 24, 0, 12)
    const empty = GalsPanicEngine.createStage(boardA, roundFixture("aimed"), 5)
    const loaded = GalsPanicEngine.createStage(boardB, roundFixture("aimed"), 5)
    empty.attackIntervalMs = loaded.attackIntervalMs = 1000000
    for (let index = 0; index < 10; index++) {
      loaded.projectiles.push({
        kind: "cross", x: 30 + index * 0.1, y: 18,
        vx: 1, vy: 0, speed: 0, ttlMs: 5000, turnRate: 0, radius: 0
      })
    }

    GalsPanicEngine.advance(boardA, empty, 750, { x: 1, y: 12 },
      { pressureMultiplier: 1.2 })
    GalsPanicEngine.advance(boardB, loaded, 750, { x: 1, y: 12 },
      { pressureMultiplier: 1.2 })

    fuzzyCompare(loaded.boss.x, empty.boss.x, 0.000001)
    fuzzyCompare(loaded.boss.y, empty.boss.y, 0.000001)
    compare(loaded.minors.length, empty.minors.length)
    for (let index = 0; index < empty.minors.length; index++) {
      fuzzyCompare(loaded.minors[index].x, empty.minors[index].x, 0.000001)
      fuzzyCompare(loaded.minors[index].y, empty.minors[index].y, 0.000001)
    }
  }

  function test_attack_profiles_data() {
    return [
      { tag: "aimed", profile: "aimed", count: 1, shape: "aimed" },
      { tag: "spread", profile: "spread", count: 2, shape: "spread" },
      { tag: "cross", profile: "cross", count: 4, shape: "cardinal" },
      { tag: "homing", profile: "homing", count: 1, shape: "homing" },
      { tag: "slow-field", profile: "slow-field", count: 1, shape: "field" },
      { tag: "spread-slow", profile: "spread-slow", count: 2, shape: "spread" },
      { tag: "x-burst", profile: "x-burst", count: 4, shape: "diagonal" },
      { tag: "spawn-aimed", profile: "spawn-aimed", count: 1, shape: "aimed" },
      { tag: "cross-aimed", profile: "cross-aimed", count: 4, shape: "cardinal" },
      { tag: "x-homing", profile: "x-homing", count: 4, shape: "diagonal" },
      { tag: "rotation", profile: "rotation", count: 1, shape: "aimed" }
    ]
  }

  function test_attack_profiles(data) {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    const stage = GalsPanicEngine.createStage(board, roundFixture(data.profile))
    const initialMinors = stage.minors.length
    const result = GalsPanicEngine.advance(board, stage, stage.attackIntervalMs, { x: 0, y: 12 })
    compare(result.emitted, data.count)
    compare(stage.projectiles.length, data.count)
    const expectedKinds = {
      "aimed": "aimed", "spread": "spread", "cross": "cross",
      "homing": "homing", "slow-field": "slow-field",
      "spread-slow": "spread", "x-burst": "x",
      "spawn-aimed": "aimed", "cross-aimed": "cross",
      "x-homing": "x", "rotation": "aimed"
    }
    for (let kindIndex = 0; kindIndex < stage.projectiles.length; kindIndex++)
      compare(stage.projectiles[kindIndex].kind, expectedKinds[data.profile])
    if (data.shape === "aimed") {
      verify(stage.projectiles[0].vx < 0)
      fuzzyCompare(stage.projectiles[0].speed, 9, 0.001)
    } else if (data.shape === "spread") {
      const dot = stage.projectiles[0].vx * stage.projectiles[1].vx
        + stage.projectiles[0].vy * stage.projectiles[1].vy
      fuzzyCompare(dot, Math.cos(24 * Math.PI / 180), 0.001)
      fuzzyCompare(stage.projectiles[0].speed, 8.5, 0.001)
    } else if (data.shape === "cardinal") {
      compare(stage.projectiles.filter(function(p) { return p.vx === 0 || p.vy === 0 }).length, 4)
    } else if (data.shape === "diagonal") {
      compare(stage.projectiles.filter(function(p) { return p.vx !== 0 && p.vy !== 0 }).length, 4)
    } else if (data.shape === "homing") {
      fuzzyCompare(stage.projectiles[0].turnRate, 0.65, 0.001)
    } else if (data.shape === "field") {
      fuzzyCompare(stage.projectiles[0].radius, 2.5, 0.001)
    }
    compare(stage.minors.length, initialMinors + (data.profile === "spawn-aimed" ? 1 : 0))
  }

  function test_aimed_attack_uses_telegraphed_player_snapshot() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    GalsPanicEngine.advance(board, stage, stage.attackIntervalMs - 650, { x: 0, y: 12 })
    const result = GalsPanicEngine.advance(board, stage, 650, { x: 39, y: 12 })
    verify(result.emitted > 0)
    verify(stage.projectiles[0].vx < 0)
    verify(stage.projectiles[0].ttlMs > 0)
  }

  function test_telegraph_reports_actual_next_kind_and_clears_at_emission() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    const stage = GalsPanicEngine.createStage(board, roundFixture("rotation"))
    stage.minors = []
    stage.boss.speed = 0
    stage.attackSequence = 3

    const started = GalsPanicEngine.advance(board, stage,
      stage.attackIntervalMs - 650, { x: 3, y: 11 })
    verify(started.telegraphed)
    compare(started.emitted, 0)
    compare(stage.telegraphTarget.x, 3)
    compare(stage.telegraphTarget.y, 11)
    compare(stage.telegraphKind, "x")

    const waiting = GalsPanicEngine.advance(board, stage, 649, { x: 30, y: 2 })
    verify(!waiting.telegraphed)
    compare(waiting.emitted, 0)
    compare(stage.telegraphTarget.x, 3)
    compare(stage.telegraphKind, "x")

    const launched = GalsPanicEngine.advance(board, stage, 1, { x: 30, y: 2 })
    compare(launched.emitted, 4)
    compare(stage.projectiles[0].kind, "x")
    compare(stage.telegraphTarget, null)
    compare(stage.telegraphKind, "")
  }

  function test_mixed_profiles_retain_each_emitted_projectile_kind_data() {
    return [
      { tag: "cross-aimed", profile: "cross-aimed", kinds: "cross,aimed" },
      { tag: "x-homing", profile: "x-homing", kinds: "x,homing" },
      { tag: "spread-slow", profile: "spread-slow", kinds: "spread,slow-field" },
      { tag: "rotation", profile: "rotation", kinds: "aimed,spread,cross,x,homing" }
    ]
  }

  function test_mixed_profiles_retain_each_emitted_projectile_kind(data) {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    const stage = GalsPanicEngine.createStage(board, roundFixture(data.profile))
    stage.minors = []
    stage.boss.speed = 0
    const actual = []
    const expected = data.kinds.split(",")
    for (let index = 0; index < expected.length; index++) {
      const warning = GalsPanicEngine.advance(board, stage,
        stage.attackIntervalMs - 650, { x: 0, y: 12 })
      verify(warning.telegraphed)
      compare(warning.emitted, 0)
      compare(stage.telegraphKind, expected[index])
      GalsPanicEngine.advance(board, stage, 650, { x: 39, y: 12 })
      verify(stage.projectiles.length > 0)
      actual.push(stage.projectiles[0].kind)
      for (let shotIndex = 1; shotIndex < stage.projectiles.length; shotIndex++)
        compare(stage.projectiles[shotIndex].kind, stage.projectiles[0].kind)
      stage.projectiles = []
    }
    compare(actual.join(","), data.kinds)
  }

  function test_projectile_trail_contact_reports_one_hit() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    BoardEngine.setCellForTest(board, 5, 12, BoardEngine.TRAIL)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    stage.boss = null; stage.minors = []
    stage.projectiles = [{ kind: "projectile", x: 4, y: 12, vx: 1, vy: 0,
      speed: 10, ttlMs: 1000, turnRate: 0 }]
    const result = GalsPanicEngine.advance(board, stage, 200, { x: 0, y: 12 })
    verify(result.hit)
    compare(result.reason, "projectile-trail")
  }

  function test_projectile_touching_start_connector_reports_trail_hit() {
    const board = BoardEngine.createBoard(20, 12, 0, 6)
    BoardEngine.advancePlayer(board, 1, 0, 0.25, true)
    const connector = board.connector.start
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    stage.boss = null; stage.minors = []
    stage.projectiles = [{ kind: "projectile",
      x: (connector.from.x + connector.to.x) * 0.5,
      y: (connector.from.y + connector.to.y) * 0.5,
      vx: 1, vy: 0, speed: 0, ttlMs: 1000, turnRate: 0 }]

    const result = GalsPanicEngine.advance(board, stage, 1,
      BoardEngine.playerPosition(board))

    verify(result.hit)
    compare(result.reason, "projectile-trail")
  }

  function test_enemy_touching_start_connector_reports_trail_hit() {
    const board = BoardEngine.createBoard(20, 12, 0, 6)
    BoardEngine.advancePlayer(board, 1, 0, 0.25, true)
    const connector = board.connector.start
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    stage.minors = []; stage.projectiles = []
    stage.boss.x = (connector.from.x + connector.to.x) * 0.5
    stage.boss.y = (connector.from.y + connector.to.y) * 0.5
    stage.boss.speed = 0

    const result = GalsPanicEngine.advance(board, stage, 1,
      BoardEngine.playerPosition(board),
      { ignoreDirectPlayerContact: true })

    verify(result.hit)
    compare(result.reason, "boss-trail")
  }

  function test_projectile_cannot_collide_beyond_remaining_lifetime() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    BoardEngine.setCellForTest(board, 6, 12, BoardEngine.TRAIL)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    stage.boss = null; stage.minors = []
    stage.projectiles = [{ kind: "projectile", x: 4, y: 12, vx: 1, vy: 0,
      speed: 10, ttlMs: 100, turnRate: 0 }]
    const result = GalsPanicEngine.advance(board, stage, 300, { x: 0, y: 12 })
    verify(!result.hit)
    compare(result.reason, "")
    compare(stage.projectiles.length, 0)
  }

  function test_slow_field_contact_applies_status_without_hit() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    const stage = GalsPanicEngine.createStage(board, roundFixture("slow-field"))
    stage.boss = null; stage.minors = []
    stage.projectiles = [{ kind: "slow-field", x: 4, y: 12, vx: 1, vy: 0,
      speed: 10, radius: 2.5, ttlMs: 1000, turnRate: 0 }]
    const result = GalsPanicEngine.advance(board, stage, 100, { x: 5, y: 12 })
    verify(!result.hit)
    compare(result.status, "player-slow")
    compare(stage.effects.playerSlowMs, 2500)
    compare(stage.projectiles.length, 0)
  }

  function test_captured_item_activates_and_clears_slot_data() {
    return [
      { tag: "time", kind: "time", duration: 0 },
      { tag: "enemy-slow", kind: "enemy-slow", duration: 5000 },
      { tag: "enemy-freeze", kind: "enemy-freeze", duration: 5000 },
      { tag: "player-speed", kind: "player-speed", duration: 4000 }
    ]
  }

  function test_captured_item_activates_and_clears_slot(data) {
    const effects = { enemySlowMs: 0, enemyFreezeMs: 0, playerSpeedMs: 0, playerSlowMs: 0 }
    const stage = { item: { kind: data.kind, x: 3, y: 4 }, minors: [], effects: effects }
    const captured = ({})
    captured[4 * 40 + 3] = true
    const result = GalsPanicEngine.resolveCapture(stage, captured, 40)
    compare(result.itemEffect, data.kind)
    compare(stage.item, null)
    if (data.kind === "enemy-slow") compare(effects.enemySlowMs, data.duration)
    if (data.kind === "enemy-freeze") compare(effects.enemyFreezeMs, data.duration)
    if (data.kind === "player-speed") compare(effects.playerSpeedMs, data.duration)
  }

  function test_uncaptured_item_remains_available() {
    const stage = { item: { kind: "time", x: 3, y: 4 }, minors: [],
      effects: { enemySlowMs: 0, enemyFreezeMs: 0, playerSpeedMs: 0, playerSlowMs: 0 } }
    const result = GalsPanicEngine.resolveCapture(stage, ({}), 40)
    compare(result.itemEffect, "")
    verify(stage.item !== null)
  }

  function test_item_spawn_sequence_is_deterministic() {
    const board = BoardEngine.createBoard(40, 24, 0, 12)
    const stage = GalsPanicEngine.createStage(board, roundFixture("aimed"))
    stage.boss = null; stage.minors = []
    const kinds = []
    for (let index = 0; index < 4; index++) {
      GalsPanicEngine.advance(board, stage, stage.itemIntervalMs, { x: 0, y: 12 })
      kinds.push(stage.item.kind)
      stage.item = null
    }
    compare(kinds.join(","), "time,enemy-slow,enemy-freeze,player-speed")
  }
}
