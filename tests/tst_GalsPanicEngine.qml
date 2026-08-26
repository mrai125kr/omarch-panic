import QtQuick
import QtTest
import "../src/BoardEngine.js" as BoardEngine
import "../src/GalsPanicEngine.js" as GalsPanicEngine

TestCase {
  name: "GalsPanicEngine"

  function roundFixture(profile) {
    return { minorEnemies: 2, bossProfile: profile, bossSpeed: 7,
      minorSpeed: 8, attackIntervalMs: 3000, itemIntervalMs: 15000 }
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

  function test_same_round_seed_replays_same_motion() {
    const boardA = BoardEngine.createBoard(40, 24, 0, 12)
    const boardB = BoardEngine.createBoard(40, 24, 0, 12)
    const stageA = GalsPanicEngine.createStage(boardA, roundFixture("cross"))
    const stageB = GalsPanicEngine.createStage(boardB, roundFixture("cross"))
    GalsPanicEngine.advance(boardA, stageA, 1750, { x: 0, y: 12 })
    GalsPanicEngine.advance(boardB, stageB, 1750, { x: 0, y: 12 })
    compare(JSON.stringify(stageA), JSON.stringify(stageB))
  }
}
