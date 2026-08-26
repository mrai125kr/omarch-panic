import QtQuick
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.mrai.omarch-panic"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight
  Accessible.name: "Open Omarch Panic"

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "OP"
    onPressed: function(button) {
      if (button === Qt.LeftButton && root.bar && root.bar.shell)
        root.bar.shell.summon(root.moduleName, "{}")
    }
  }
}
