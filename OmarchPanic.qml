import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Commons as Commons
import "src"

Item {
  id: root

  property var shell: null
  property var manifest: null
  property bool opened: false
  property var launchPayload: ({})
  property var targetScreen: null
  property bool closing: false
  property int initialWindowWidth: 1200
  property int initialWindowHeight: 750
  property size effectiveMinimumSize: Qt.size(800, 500)
  property int usableX: 0
  property int usableY: 0
  property int usableWidth: 1200
  property int usableHeight: 750
  property ElapsedTimer productionElapsedClock: ElapsedTimer {}

  Binding { target: Theme; property: "shellPaletteAvailable"; value: true }
  Binding { target: Theme; property: "shellBackground"; value: Commons.Color.background }
  Binding { target: Theme; property: "shellForeground"; value: Commons.Color.foreground }
  Binding { target: Theme; property: "shellAccent"; value: Commons.Color.accent }
  Binding { target: Theme; property: "shellUrgent"; value: Commons.Color.urgent }

  function focusedScreen() {
    const focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    const screens = Quickshell.screens || []
    for (let index = 0; index < screens.length; index++)
      if (screens[index] && screens[index].name === focusedName) return screens[index]
    return screens.length > 0 ? screens[0] : null
  }

  function screenForMonitor(monitor) {
    if (!monitor) return null
    const screens = Quickshell.screens || []
    for (let index = 0; index < screens.length; index++)
      if (screens[index] && screens[index].name === monitor.name) return screens[index]
    return null
  }

  function handleGameMonitorChange() {
    if (!root.opened) return false
    const toplevel = Hyprland.activeToplevel
    if (!toplevel || toplevel.title !== "Omarch Panic") return false
    const monitor = toplevel.monitor || Hyprland.focusedMonitor
    const nextScreen = screenForMonitor(monitor)
    const identity = monitor && monitor.name ? monitor.name : (nextScreen ? nextScreen.name : "")
    if (!nextScreen || !controller.handleMonitorChange(identity)) return false
    root.targetScreen = nextScreen
    configureWindowGeometry()
    placementTimer.attempts = 0
    placementTimer.phase = 4
    placementTimer.restart()
    return true
  }

  function configureWindowGeometry() {
    const monitor = Hyprland.monitorFor(root.targetScreen) || Hyprland.focusedMonitor
    const screenWidth = monitor ? monitor.width : (root.targetScreen ? root.targetScreen.width : 1200)
    const screenHeight = monitor ? monitor.height : (root.targetScreen ? root.targetScreen.height : 750)
    const reserved = monitor && monitor.lastIpcObject && monitor.lastIpcObject.reserved
      ? monitor.lastIpcObject.reserved : [0, 0, 0, 0]
    const left = Math.max(0, Number(reserved[0]) || 0)
    const top = Math.max(0, Number(reserved[1]) || 0)
    const right = Math.max(0, Number(reserved[2]) || 0)
    const bottom = Math.max(0, Number(reserved[3]) || 0)
    usableX = (monitor ? monitor.x : 0) + left
    usableY = (monitor ? monitor.y : 0) + top
    usableWidth = Math.max(1, screenWidth - left - right)
    usableHeight = Math.max(1, screenHeight - top - bottom)
    const fittedWidth = Math.max(1, Math.floor(Math.min(1200, usableWidth, usableHeight * 1.6)))
    initialWindowWidth = fittedWidth
    initialWindowHeight = Math.max(1, Math.floor(fittedWidth / 1.6))
    const permitsMinimum = usableWidth >= 800 && usableHeight >= 500
    effectiveMinimumSize = permitsMinimum
      ? Qt.size(800, 500) : Qt.size(initialWindowWidth, initialWindowHeight)
  }

  function open(payloadJson) {
    var payload = ({})
    try { payload = JSON.parse(payloadJson || "{}") } catch (error) { payload = ({}) }
    root.launchPayload = payload
    root.targetScreen = focusedScreen()
    if (!root.targetScreen) {
      console.warn("Omarch Panic: no usable screen")
      root.dismiss()
      return
    }
    configureWindowGeometry()
    controller.monitorIdentity = root.targetScreen.name || ""
    controller.showTitle()
    root.opened = true
    Qt.callLater(function() {
      if (root.opened) {
        keyCatcher.forceActiveFocus()
        placementTimer.attempts = 0
        placementTimer.phase = 0
        placementTimer.restart()
      }
    })
  }

  function finishClose(notifyShell) {
    if (root.closing) return
    root.closing = true
    placementTimer.stop()
    controller.clearInput()
    if (controller.state !== "closed") {
      controller.showTitle()
      controller.state = "closed"
    }
    audioBus.stopAll()
    root.opened = false
    root.launchPayload = ({})
    if (notifyShell && root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "io.github.mrai.omarch-panic")
    root.closing = false
  }

  function close() {
    finishClose(false)
  }

  function dismiss() {
    finishClose(true)
  }

  GameController {
    id: controller
    elapsedClock: root.productionElapsedClock
    onCloseRequested: root.dismiss()
  }

  AudioBus {
    id: audioBus
    controller: controller
  }

  Connections {
    target: Hyprland
    function onActiveToplevelChanged() {
      const active = Hyprland.activeToplevel
      if (root.opened && (!active || active.title !== "Omarch Panic")) {
        controller.pause()
        controller.clearInput()
      } else if (root.opened) {
        root.handleGameMonitorChange()
      }
    }
    function onFocusedMonitorChanged() { root.handleGameMonitorChange() }
  }

  Connections {
    target: root.opened && Hyprland.activeToplevel
      && Hyprland.activeToplevel.title === "Omarch Panic" ? Hyprland.activeToplevel : null
    ignoreUnknownSignals: true
    function onMonitorChanged() { root.handleGameMonitorChange() }
  }

  Timer {
    id: placementTimer
    interval: 75
    repeat: true
    property int attempts: 0
    property int phase: 0

    onTriggered: {
      attempts++
      const toplevel = Hyprland.activeToplevel
      if (!root.opened || attempts > 40) {
        stop()
        return
      }
      if (!toplevel || toplevel.title !== "Omarch Panic") return
      if (phase === 0 || phase === 2 || phase === 4) {
        Hyprland.refreshToplevels()
        phase++
        return
      }
      if (phase === 1) {
        if (toplevel.lastIpcObject && Number(toplevel.lastIpcObject.fullscreen) !== 0)
          Hyprland.dispatch('hl.dsp.window.fullscreen({ mode = "fullscreen" })')
        phase++
        return
      }
      if (phase === 3) {
        if (!toplevel.lastIpcObject || Number(toplevel.lastIpcObject.floating) === 0)
          Hyprland.dispatch('hl.dsp.window.float({ action = "toggle" })')
        phase++
        return
      }
      if (phase === 5) {
        Hyprland.dispatch("hl.dsp.window.resize({ x = " + root.initialWindowWidth
          + ", y = " + root.initialWindowHeight + ", relative = false })")
        phase++
        return
      }
      const targetX = root.usableX + Math.max(0, Math.round((root.usableWidth - root.initialWindowWidth) / 2))
      const targetY = root.usableY + Math.max(0, Math.round((root.usableHeight - root.initialWindowHeight) / 2))
      Hyprland.dispatch("hl.dsp.window.move({ x = " + targetX + ", y = " + targetY + ", relative = false })")
      stop()
    }
  }

  FloatingWindow {
    id: panel
    screen: root.targetScreen
    visible: root.opened
    title: "Omarch Panic"
    color: Theme.background
    implicitWidth: root.initialWindowWidth
    implicitHeight: root.initialWindowHeight
    minimumSize: root.effectiveMinimumSize
    fullscreen: false

    onVisibleChanged: {
      if (!visible && root.opened) root.finishClose(true)
    }
    Rectangle {
      anchors.fill: parent
      color: Theme.background
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: true
      Keys.priority: Keys.BeforeItem

      Keys.onPressed: function(event) {
        const key = event.key
        const allowed = key === Qt.Key_Left || key === Qt.Key_Right || key === Qt.Key_Up || key === Qt.Key_Down
          || key === Qt.Key_Space || key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Escape
        if (!allowed) return
        if ((key === Qt.Key_Space || key === Qt.Key_Escape) && event.isAutoRepeat) {
          event.accepted = true
          return
        }
        if (key === Qt.Key_Escape) {
          if (controller.state === "playing") controller.pause()
          else if (controller.state === "paused") controller.resume()
          else root.dismiss()
          event.accepted = true
          return
        }
        if (screens.handlePress(key)) {
          event.accepted = true
          return
        }
        if (controller.state === "playing" && key !== Qt.Key_Return && key !== Qt.Key_Enter) {
          controller.pressKey(key, event.isAutoRepeat)
          event.accepted = true
        }
      }

      Keys.onReleased: function(event) {
        const key = event.key
        if (key !== Qt.Key_Left && key !== Qt.Key_Right && key !== Qt.Key_Up && key !== Qt.Key_Down && key !== Qt.Key_Space) return
        if (key === Qt.Key_Space && event.isAutoRepeat) {
          event.accepted = true
          return
        }
        controller.releaseKey(key, event.isAutoRepeat)
        event.accepted = true
      }

      Item {
        id: gameRoot
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height * 1.6)
        height: width / 1.6

        GameCanvas {
          anchors.fill: parent
          controller: controller
          visible: controller.state === "playing" || controller.state === "paused" || controller.state === "life-lost"
        }

        GameScreens {
          id: screens
          anchors.fill: parent
          controller: controller
          onCloseRequested: root.dismiss()
        }
      }
    }
  }
}
