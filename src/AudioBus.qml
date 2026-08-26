import QtQuick
import QtMultimedia

QtObject {
  id: root

  property var controller: null
  property double _lastMovementCueMilliseconds: -1000
  readonly property int movementCueMinimumInterval: 160

  property ManagedEffect titleLoop: ManagedEffect {
    cueName: "title-loop"
    source: Qt.resolvedUrl("../assets/audio/title-loop.wav")
    loops: SoundEffect.Infinite
    volume: 0.15
  }
  property ManagedEffect playLoop: ManagedEffect {
    cueName: "play-loop"
    source: Qt.resolvedUrl("../assets/audio/play-loop.wav")
    loops: SoundEffect.Infinite
    volume: 0.12
  }
  property ManagedEffect moveCue: ManagedEffect {
    cueName: "move"
    source: Qt.resolvedUrl("../assets/audio/move.wav")
    volume: 0.06
  }
  property ManagedEffect retractCue: ManagedEffect {
    cueName: "retract"
    source: Qt.resolvedUrl("../assets/audio/retract.wav")
    volume: 0.30
  }
  property ManagedEffect claimCue: ManagedEffect {
    cueName: "claim"
    source: Qt.resolvedUrl("../assets/audio/claim.wav")
    volume: 0.34
  }
  property ManagedEffect hitCue: ManagedEffect {
    cueName: "hit"
    source: Qt.resolvedUrl("../assets/audio/hit.wav")
    volume: 0.42
  }
  property ManagedEffect attackCue: ManagedEffect {
    cueName: "attack"
    source: Qt.resolvedUrl("../assets/audio/attack.wav")
    volume: 0.32
  }
  property ManagedEffect itemCue: ManagedEffect {
    cueName: "item"
    source: Qt.resolvedUrl("../assets/audio/item.wav")
    volume: 0.36
  }
  property ManagedEffect warningCue: ManagedEffect {
    cueName: "warning"
    source: Qt.resolvedUrl("../assets/audio/warning.wav")
    volume: 0.30
  }
  property ManagedEffect clearCue: ManagedEffect {
    cueName: "clear"
    source: Qt.resolvedUrl("../assets/audio/clear.wav")
    volume: 0.40
  }
  property ManagedEffect endingCue: ManagedEffect {
    cueName: "ending"
    source: Qt.resolvedUrl("../assets/audio/ending.wav")
    volume: 0.40
  }

  component ManagedEffect: SoundEffect {
    required property string cueName
    property bool sourceEnabled: true
    property bool warned: false

    onStatusChanged: {
      if (status === SoundEffect.Error && sourceEnabled) {
        sourceEnabled = false
        stop()
        if (!warned) {
          warned = true
          console.warn("Omarch Panic: audio disabled for " + cueName)
        }
      }
    }
  }

  function restart(effect) {
    if (!effect || !effect.sourceEnabled) return
    effect.stop()
    effect.play()
  }

  function startLoop(effect) {
    if (effect && effect.sourceEnabled && !effect.playing) effect.play()
  }

  function stopAll() {
    titleLoop.stop()
    playLoop.stop()
    moveCue.stop()
    retractCue.stop()
    claimCue.stop()
    hitCue.stop()
    attackCue.stop()
    itemCue.stop()
    warningCue.stop()
    clearCue.stop()
    endingCue.stop()
  }

  function syncLoop() {
    const state = controller ? controller.state : "closed"
    const wantsTitle = state === "title" || state === "round-intro" || state === "round-clear" || state === "ending"
    const wantsPlay = state === "playing"
    if (wantsTitle) startLoop(titleLoop)
    else titleLoop.stop()
    if (wantsPlay) startLoop(playLoop)
    else playLoop.stop()
  }

  function play(name) {
    if (name === "title-loop" || name === "play-loop") {
      syncLoop()
      return
    }
    if (name === "move" || name === "trail") {
      const now = Date.now()
      if (now - _lastMovementCueMilliseconds < movementCueMinimumInterval) return
      _lastMovementCueMilliseconds = now
    }
    const effects = {
      "move": moveCue,
      "trail": moveCue,
      "retract": retractCue,
      "claim": claimCue,
      "hit": hitCue,
      "attack": attackCue,
      "item": itemCue,
      "warning": warningCue,
      "clear": clearCue,
      "ending": endingCue
    }
    restart(effects[name])
  }

  property Connections controllerConnections: Connections {
    target: root.controller
    function onStateChanged() {
      if (root.controller && root.controller.state === "ending") root.play("ending")
      root.syncLoop()
    }
    function onSoundRequested(name) { root.play(name) }
  }
}
