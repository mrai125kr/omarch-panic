import QtQuick
import Quickshell
import Quickshell.Hyprland
import "src"

Item {
  id: root

  property var shell: null
  property var manifest: null
  property bool opened: false
  property var launchPayload: ({})
  property var targetScreen: null

  function focusedScreen() {
    const focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    const screens = Quickshell.screens || []
    for (let index = 0; index < screens.length; index++)
      if (screens[index] && screens[index].name === focusedName) return screens[index]
    return screens.length > 0 ? screens[0] : null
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
    controller.showTitle()
    root.opened = true
    Qt.callLater(function() {
      if (root.opened) {
        keyCatcher.forceActiveFocus()
        placementTimer.attempts = 0
        placementTimer.restart()
      }
    })
  }

  function close() {
    controller.clearInput()
    controller.showTitle()
    controller.state = "closed"
    root.opened = false
    root.launchPayload = ({})
  }

  function dismiss() {
    root.close()
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "io.github.mrai.omarch-panic")
  }

  GameController {
    id: controller
    onCloseRequested: root.dismiss()
  }

  AudioBus {
    controller: controller
  }

  Timer {
    id: placementTimer
    interval: 75
    repeat: true
    property int attempts: 0

    onTriggered: {
      attempts++
      const toplevel = Hyprland.activeToplevel
      if (!root.opened || attempts > 12) {
        stop()
        return
      }
      if (!toplevel || toplevel.title !== "Omarch Panic") return
      if (!toplevel.lastIpcObject || toplevel.lastIpcObject.floating !== true)
        Hyprland.dispatch('hl.dsp.window.float({ action = "toggle" })')
      Hyprland.dispatch("hl.dsp.window.resize({ x = 1200, y = 750, relative = false })")
      const monitor = Hyprland.monitorFor(root.targetScreen) || Hyprland.focusedMonitor
      if (monitor) {
        const targetX = monitor.x + Math.round((monitor.width - 1200) / 2)
        const targetY = monitor.y + Math.round((monitor.height - 750) / 2)
        Hyprland.dispatch("hl.dsp.window.move({ x = " + targetX + ", y = " + targetY + ", relative = false })")
      }
      stop()
    }
  }

  FloatingWindow {
    id: panel
    screen: root.targetScreen
    visible: root.opened
    title: "Omarch Panic"
    color: Theme.background
    implicitWidth: 1200
    implicitHeight: 750
    width: 1200
    height: 750
    minimumSize: Qt.size(800, 500)
    fullscreen: false

    onWindowConnected: {
      const backingWindow = panel.contentItem ? panel.contentItem.QsWindow.window : null
      if (backingWindow) {
        backingWindow["flags"] = Qt.Dialog | Qt.WindowTitleHint | Qt.WindowSystemMenuHint
          | Qt.WindowMinMaxButtonsHint | Qt.WindowCloseButtonHint
      }
    }

    onVisibleChanged: {
      if (!visible) {
        controller.pause()
        controller.clearInput()
        if (root.opened) {
          root.opened = false
          root.launchPayload = ({})
          if (root.shell && typeof root.shell.hide === "function")
            root.shell.hide((root.manifest && root.manifest.id) || "io.github.mrai.omarch-panic")
        }
      }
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

      Connections {
        target: keyCatcher.QsWindow.window
        function onActiveChanged() {
          if (target && target["active"] === false) {
            controller.pause()
            controller.clearInput()
          }
        }
      }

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
          controller.pressKey(key)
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
        controller.releaseKey(key)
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
