import QtQuick
import "BoardEngine.js" as BoardEngine
import "GalsPanicEngine.js" as GalsPanicEngine
import "RoundData.js" as RoundData

QtObject {
  id: root

  property string state: "closed"
  property int roundIndex: -1
  property var round: null
  property var board: null
  property int lives: 3
  property real secondsRemaining: 0
  property real claimRatio: 0
  property var heldDirections: ({})
  property bool spaceHeld: false
  property bool hudWarning: false
  property real speedMultiplier: 1
  property bool autoTick: true
  readonly property bool testHooksEnabled: !autoTick
  property bool showControlHint: false
  property string monitorIdentity: ""

  property var stage: null
  readonly property var boss: {
    const revision = _stageRevision
    return stage ? stage.boss : null
  }
  readonly property var minorEnemies: {
    const revision = _stageRevision
    return stage ? stage.minors : []
  }
  readonly property var projectiles: {
    const revision = _stageRevision
    return stage ? stage.projectiles : []
  }
  readonly property var fieldItem: {
    const revision = _stageRevision
    return stage ? stage.item : null
  }
  readonly property var activeEffects: {
    const revision = _stageRevision
    return stage ? stage.effects : ({})
  }
  readonly property var telegraphTarget: {
    const revision = _stageRevision
    return stage ? stage.telegraphTarget : null
  }
  readonly property string telegraphKind: {
    const revision = _stageRevision
    return stage ? stage.telegraphKind : ""
  }

  readonly property real fixedStepMilliseconds: 1000 / 60
  readonly property real maximumSimulationFrameMilliseconds: 1000
  readonly property real playerSpeed: 30
  readonly property real roundClearTarget: 0.80
  readonly property real directionBufferMilliseconds: 200

  property real _accumulatedMilliseconds: 0
  property real _stateElapsedMilliseconds: 0
  property real _roundElapsedMilliseconds: 0
  property var _directionOrder: []
  property bool _hitGuarded: false
  property int _lastWarningSecond: 11
  property string _pausedState: "playing"
  property real _stationaryMilliseconds: 0
  property var _roundStartCell: ({ x: 0, y: 0 })
  property var _bufferedDirection: null
  property real _bufferedDirectionMilliseconds: 0
  property bool _drawStartRequiresFreshInput: false
  property bool _adjacentDrawArmed: false
  property var _presentationPreviousPosition: null
  property var _presentationCurrentPosition: null
  property var presentationPosition: null
  property int _stageRevision: 0
  property int _stageSeedSequence: 0
  property real _damageGraceMilliseconds: 0

  signal frameChanged()
  signal soundRequested(string name)
  signal closeRequested()

  property FrameAnimation tickTimer: FrameAnimation {
    running: root.autoTick && (root.state === "playing" ||
      root.state === "round-intro" || root.state === "life-lost")
    onRunningChanged: {
      if (running) root._synchronizeElapsedClock(false)
    }
    onTriggered: {
      root._productionTick()
    }
  }
  property var elapsedClock: null

  Component.onCompleted: {
    _synchronizeElapsedClock(false)
  }

  function showTitle() {
    _synchronizeElapsedClock(false)
    clearInput()
    state = "title"
    roundIndex = -1
    round = null
    board = null
    stage = null
    secondsRemaining = 0
    claimRatio = 0
    hudWarning = false
    speedMultiplier = 1
    showControlHint = false
    _accumulatedMilliseconds = 0
    _snapPresentation()
  }

  function startCampaign() {
    lives = 3
    startRound(0)
  }

  function startRound(index) {
    const selectedRound = RoundData.at(index)
    if (!selectedRound)
      throw new Error("round index out of range: " + index)
    _synchronizeElapsedClock(false)
    roundIndex = index
    round = selectedRound
    _createRoundInstance()
    state = "round-intro"
    _stateElapsedMilliseconds = 0
    frameChanged()
  }

  function _createRoundInstance() {
    clearInput()
    board = BoardEngine.createBoard(120, 68, 0, 34)
    BoardEngine.rebuildContour(board)
    _stageSeedSequence++
    stage = GalsPanicEngine.createStage(board, round, _stageSeedSequence)
    secondsRemaining = round.seconds
    claimRatio = 0
    hudWarning = secondsRemaining <= 20
    speedMultiplier = 1
    _roundElapsedMilliseconds = 0
    _accumulatedMilliseconds = 0
    _hitGuarded = false
    _damageGraceMilliseconds = 0
    _lastWarningSecond = 11
    _stationaryMilliseconds = 0
    _drawStartRequiresFreshInput = false
    _adjacentDrawArmed = false
    _roundStartCell = { x: board.player.x, y: board.player.y }
    showControlHint = roundIndex === 0
    _snapPresentation()
  }

  function pressKey(key, autoRepeat) {
    if (key === Qt.Key_Escape) {
      if (state === "playing") pause()
      else if (state === "paused") resume()
      else closeRequested()
      return
    }
    if (key === Qt.Key_Space) {
      if (state === "round-clear") {
        nextRound()
        return
      }
      if (state !== "playing" || spaceHeld) return
      spaceHeld = true
      _drawStartRequiresFreshInput = false
      _adjacentDrawArmed = true
      BoardEngine.pressSpace(board)
      soundRequested("trail")
      frameChanged()
      return
    }
    const direction = _directionForKey(key)
    if (!direction || state !== "playing") return
    if (autoRepeat === true) return
    _drawStartRequiresFreshInput = false
    _adjacentDrawArmed = true
    const directions = Object.assign({}, heldDirections)
    directions[key] = true
    heldDirections = directions
    const order = _directionOrder.filter(function(value) { return value !== key })
    order.push(key)
    _directionOrder = order
    _bufferedDirection = { x: direction.x, y: direction.y }
    _bufferedDirectionMilliseconds = directionBufferMilliseconds
  }

  function releaseKey(key, autoRepeat) {
    if (key === Qt.Key_Space) {
      if (!spaceHeld) return
      spaceHeld = false
      if (state === "playing") {
        BoardEngine.releaseSpace(board)
        if (board.mode === "retracting") soundRequested("retract")
        frameChanged()
      }
      return
    }
    const direction = _directionForKey(key)
    if (!direction) return
    if (autoRepeat === true) return
    const directions = Object.assign({}, heldDirections)
    delete directions[key]
    heldDirections = directions
    _directionOrder = _directionOrder.filter(function(value) { return value !== key })
  }

  function _directionForKey(key) {
    if (key === Qt.Key_Left) return { x: -1, y: 0 }
    if (key === Qt.Key_Right) return { x: 1, y: 0 }
    if (key === Qt.Key_Up) return { x: 0, y: -1 }
    if (key === Qt.Key_Down) return { x: 0, y: 1 }
    return null
  }

  function _activeDirection() {
    const candidates = _heldDirectionCandidates()
    return candidates.length > 0 ? candidates[0] : null
  }

  function _heldDirectionCandidates() {
    const candidates = []
    for (let index = _directionOrder.length - 1; index >= 0; index--) {
      const key = _directionOrder[index]
      if (heldDirections[key]) candidates.push(_directionForKey(Number(key)))
    }
    return candidates
  }

  function _directionsMatch(first, second) {
    return first && second && first.x === second.x && first.y === second.y
  }

  function _movementDirectionCandidates() {
    const held = _heldDirectionCandidates()
    if (!_bufferedDirection) return held
    const candidates = [_bufferedDirection]
    for (let index = 0; index < held.length; index++)
      if (!_directionsMatch(held[index], _bufferedDirection))
        candidates.push(held[index])
    return candidates
  }

  function _directionWasApplied(before, after, direction) {
    return (after.x - before.x) * direction.x
      + (after.y - before.y) * direction.y > 0.000001
  }

  function _advancePlayerWithHeldDirections(normalDistance) {
    const candidates = _movementDirectionCandidates()
    if (candidates.length === 0) {
      return board.motion
        ? BoardEngine.advancePlayer(board, 0, 0, normalDistance, spaceHeld)
        : null
    }
    let lastResult = null
    for (let index = 0; index < candidates.length; index++) {
      const direction = candidates[index]
      const before = BoardEngine.playerPosition(board)
      const wasOnBoundary = board.mode === "boundary"
      lastResult = BoardEngine.advancePlayer(board, direction.x, direction.y,
        normalDistance, spaceHeld && !_drawStartRequiresFreshInput,
        _adjacentDrawArmed)
      const after = BoardEngine.playerPosition(board)
      if (wasOnBoundary && board.mode === "boundary" && lastResult.moved)
        _adjacentDrawArmed = false
      if (_directionsMatch(direction, _bufferedDirection)
          && _directionWasApplied(before, after, direction)) {
        _bufferedDirection = null
        _bufferedDirectionMilliseconds = 0
      }
      if (lastResult.moved || lastResult.closed) return lastResult
    }
    return lastResult
  }

  function _ageBufferedDirection(milliseconds) {
    if (!_bufferedDirection) return
    _bufferedDirectionMilliseconds = Math.max(0,
      _bufferedDirectionMilliseconds - milliseconds)
    if (_bufferedDirectionMilliseconds <= 0.0001) {
      _bufferedDirection = null
      _bufferedDirectionMilliseconds = 0
    }
  }

  function advance(milliseconds) {
    if (typeof milliseconds !== "number" || !isFinite(milliseconds) || milliseconds <= 0)
      return
    const simulationMilliseconds = Math.min(milliseconds,
      maximumSimulationFrameMilliseconds)
    const creditedMilliseconds = autoTick ? simulationMilliseconds : milliseconds
    if (state === "round-intro" || state === "life-lost") {
      _advanceStateTimer(creditedMilliseconds)
      return
    }
    const wasPlaying = state === "playing"
    if (wasPlaying && !autoTick
        && milliseconds > maximumSimulationFrameMilliseconds) {
      if (!_advanceRoundClock(creditedMilliseconds)) {
        _accumulatedMilliseconds = 0
        frameChanged()
        return
      }
      _accumulatedMilliseconds = 0
      _refreshPresentation()
      frameChanged()
      return
    }
    _accumulatedMilliseconds += simulationMilliseconds
    while (_accumulatedMilliseconds + 0.000001 >= fixedStepMilliseconds) {
      if (wasPlaying && !_advanceRoundClock(fixedStepMilliseconds)) {
        _accumulatedMilliseconds = 0
        frameChanged()
        return
      }
      _fixedStep(fixedStepMilliseconds)
      _accumulatedMilliseconds = Math.max(0,
        _accumulatedMilliseconds - fixedStepMilliseconds)
      if (state !== "playing") {
        _accumulatedMilliseconds = 0
        break
      }
    }
    if (wasPlaying && state === "playing") {
      _refreshPresentation()
      frameChanged()
    }
  }

  function _productionTick() {
    _synchronizeElapsedClock(state === "playing" || state === "round-intro" ||
      state === "life-lost")
  }

  function _synchronizeElapsedClock(advanceCurrentState) {
    if (!elapsedClock) return
    const milliseconds = typeof elapsedClock.restartNs === "function"
      ? elapsedClock.restartNs() / 1000000
      : elapsedClock.restartMs()
    if (advanceCurrentState) advance(milliseconds)
  }

  function beginPlaying() {
    if (state !== "round-intro") return
    _synchronizeElapsedClock(false)
    state = "playing"
    _stateElapsedMilliseconds = 0
    frameChanged()
  }

  function _advanceRoundClock(milliseconds) {
    const previousSeconds = secondsRemaining
    _roundElapsedMilliseconds += milliseconds
    secondsRemaining = Math.max(0, round.seconds - _roundElapsedMilliseconds / 1000)
    hudWarning = secondsRemaining <= 20
    _emitWarnings(previousSeconds, secondsRemaining)
    const elapsedFraction = Math.max(0,
      Math.min(1, _roundElapsedMilliseconds / (round.seconds * 1000)))
    speedMultiplier = Math.min(1.35,
      BoardEngine.speedMultiplier(elapsedFraction, 1, round.speedRamp))
    if (secondsRemaining > 0) return true
    _loseLife(false, true)
    return false
  }

  function _fixedStep(milliseconds) {
    if (state !== "playing") return

    _presentationPreviousPosition = _presentationCurrentPosition
    const dt = milliseconds / 1000
    const normalDistance = playerSpeed * dt * _playerEffectMultiplier()
    let movedThisStep = false
    if (board.mode === "retracting") {
      const retraction = BoardEngine.advanceRetraction(board, normalDistance)
      if (retraction.moved) {
        movedThisStep = true
        _hideControlHintForMovement()
      }
    } else {
      const result = _advancePlayerWithHeldDirections(normalDistance)
      if (result) {
        if (result.moved) {
          movedThisStep = true
          _hideControlHintForMovement()
          if (result.reason === "drawing") soundRequested("trail")
          else if (result.reason === "boundary") soundRequested("move")
        }
        if (result.closed) {
          _drawStartRequiresFreshInput = true
          _adjacentDrawArmed = false
          const closure = BoardEngine.resolveClosure(board, stage.boss, stage.minors)
          claimRatio = closure.ratio
          const capture = GalsPanicEngine.resolveCapture(stage, closure.newlyClaimed, board.width)
          _applyItemEffect(capture.itemEffect)
          soundRequested("claim")
          if (_isRoundClear(claimRatio)) {
            _clearRound()
            return
          }
        }
      }
    }
    const damageGraceActive = _damageGraceMilliseconds > 0
    const hazards = GalsPanicEngine.advance(board, stage, milliseconds,
      BoardEngine.playerPosition(board),
      {
        ignoreDirectPlayerContact: damageGraceActive,
        pressureMultiplier: speedMultiplier,
        playerDirection: _activeDirection() || board.lastDirection,
        playerDrawing: board.mode !== "boundary"
      })
    _stageRevision++
    if (hazards.telegraphed) soundRequested("attack")
    if (hazards.emitted > 0) soundRequested("attack")
    if (hazards.hit) _loseLife(false)
    else if (hazards.status === "player-slow")
      stage.effects.playerSlowMs = Math.max(stage.effects.playerSlowMs, 2500)
    if (state === "playing")
      _damageGraceMilliseconds = Math.max(0,
        _damageGraceMilliseconds - milliseconds)
    _advanceControlHint(milliseconds, movedThisStep)
    if (state === "playing") _ageBufferedDirection(milliseconds)
    if (state === "playing")
      _presentationCurrentPosition = BoardEngine.playerPosition(board)
  }

  function _snapPresentation() {
    const position = board ? BoardEngine.playerPosition(board) : null
    _presentationPreviousPosition = position
      ? { x: position.x, y: position.y } : null
    _presentationCurrentPosition = position
      ? { x: position.x, y: position.y } : null
    presentationPosition = position
      ? { x: position.x, y: position.y } : null
  }

  function _refreshPresentation() {
    if (!_presentationPreviousPosition || !_presentationCurrentPosition) {
      _snapPresentation()
      return
    }
    const alpha = Math.max(0, Math.min(1,
      _accumulatedMilliseconds / fixedStepMilliseconds))
    presentationPosition = {
      x: _presentationPreviousPosition.x +
        (_presentationCurrentPosition.x - _presentationPreviousPosition.x) * alpha,
      y: _presentationPreviousPosition.y +
        (_presentationCurrentPosition.y - _presentationPreviousPosition.y) * alpha
    }
  }

  function _advanceStateTimer(milliseconds) {
    if (state === "round-intro") {
      _stateElapsedMilliseconds += milliseconds
      if (_stateElapsedMilliseconds >= 1500) {
        beginPlaying()
        return
      }
      frameChanged()
      return
    }
    if (state === "life-lost") {
      _stateElapsedMilliseconds += milliseconds
      if (_stateElapsedMilliseconds >= 600) {
        state = "playing"
        _stateElapsedMilliseconds = 0
        _damageGraceMilliseconds = 1000
        _hitGuarded = false
        _accumulatedMilliseconds = 0
        _snapPresentation()
      }
      frameChanged()
    }
  }

  function _playerEffectMultiplier() {
    if (!stage) return 1
    const boosted = stage.effects.playerSpeedMs > 0 ? 1.25 : 1
    const slowed = stage.effects.playerSlowMs > 0 ? 0.70 : 1
    return Math.min(1.25, boosted * slowed)
  }

  function _applyItemEffect(itemEffect) {
    if (!itemEffect) return
    soundRequested("item")
    if (itemEffect !== "time") return
    const nextRemaining = Math.min(190, secondsRemaining + 10)
    _roundElapsedMilliseconds = (round.seconds - nextRemaining) * 1000
    secondsRemaining = nextRemaining
    hudWarning = secondsRemaining <= 20
  }

  function _isRoundClear(ratio) {
    return ratio >= roundClearTarget
  }

  function _hideControlHintForMovement() {
    showControlHint = false
    _stationaryMilliseconds = 0
  }

  function _advanceControlHint(milliseconds, movedThisStep) {
    if (movedThisStep || state !== "playing" || board.mode !== "boundary" ||
        board.player.x !== _roundStartCell.x || board.player.y !== _roundStartCell.y) {
      if (!movedThisStep) _stationaryMilliseconds = 0
      return
    }
    _stationaryMilliseconds += milliseconds
    if (_stationaryMilliseconds >= 5000) showControlHint = true
  }

  function _emitWarnings(previousRemaining, currentRemaining) {
    const previousWhole = Math.ceil(previousRemaining)
    const currentWhole = Math.ceil(currentRemaining)
    for (let second = Math.min(10, previousWhole - 1); second >= Math.max(1, currentWhole); second--) {
      if (second < _lastWarningSecond) {
        soundRequested("warning")
        _lastWarningSecond = second
      }
    }
  }

  function clearInput() {
    heldDirections = ({})
    _directionOrder = []
    _bufferedDirection = null
    _bufferedDirectionMilliseconds = 0
    _drawStartRequiresFreshInput = false
    _adjacentDrawArmed = false
    if (spaceHeld && board) BoardEngine.releaseSpace(board)
    spaceHeld = false
  }

  function pause() {
    if (state !== "playing") return
    _synchronizeElapsedClock(true)
    if (state !== "playing") return
    _pausedState = state
    clearInput()
    state = "paused"
  }

  function handleMonitorChange(identity) {
    if (!identity || identity === monitorIdentity) return false
    monitorIdentity = identity
    const wasPlaying = state === "playing"
    pause()
    if (!wasPlaying) clearInput()
    return true
  }

  function resume() {
    if (state !== "paused") return
    _synchronizeElapsedClock(false)
    state = _pausedState
  }

  function _loseLife(ignoreGuard, timedOut) {
    if (_hitGuarded && !ignoreGuard) return
    _hitGuarded = true
    clearInput()
    lives--
    soundRequested("hit")
    _stateElapsedMilliseconds = 0
    _damageGraceMilliseconds = 0
    if (lives <= 0) {
      state = "game-over"
    } else {
      if (timedOut === true) {
        _roundElapsedMilliseconds = 0
        secondsRemaining = round.seconds
        hudWarning = secondsRemaining <= 20
        speedMultiplier = 1
        _lastWarningSecond = 11
      }
      BoardEngine.cancelActiveDraw(board)
      GalsPanicEngine.consumeImmediateAttack(stage)
      _stageRevision++
      state = "life-lost"
    }
    _snapPresentation()
  }

  function retryRound() {
    if (roundIndex < 0) return
    lives = 3
    startRound(roundIndex)
  }

  function _clearRound() {
    clearInput()
    soundRequested("clear")
    state = roundIndex === RoundData.count() - 1 ? "ending" : "round-clear"
    _snapPresentation()
  }

  function nextRound() {
    if (state !== "round-clear") return
    startRound(roundIndex + 1)
  }

  function _requireTestHooks() {
    if (!testHooksEnabled) throw new Error("test hook disabled")
  }

  function beginPlayForTest() {
    _requireTestHooks()
    if (state !== "round-intro") throw new Error("round is not in intro")
    beginPlaying()
  }

  function loseLifeForTest() {
    _requireTestHooks()
    _loseLife(true)
  }

  function clearRoundForTest() {
    _requireTestHooks()
    _clearRound()
  }
}
