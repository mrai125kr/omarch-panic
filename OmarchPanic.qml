import QtQuick

Item {
  id: root

  property var shell: null
  property var manifest: null
  property bool opened: false
  property var launchPayload: ({})

  function open(payloadJson) {
    var payload = ({})
    try { payload = JSON.parse(payloadJson || "{}") } catch (error) { payload = ({}) }
    root.launchPayload = payload
    root.opened = true
  }

  function close() {
    root.opened = false
    root.launchPayload = ({})
  }

  function dismiss() {
    root.close()
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "io.github.mrai.omarch-panic")
  }
}
