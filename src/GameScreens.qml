pragma ComponentBehavior: Bound

import QtQuick
import "RoundData.js" as RoundData
import "."

Item {
  id: root

  required property var controller
  signal closeRequested()

  property int menuSelection: 0
  readonly property string screenState: controller ? controller.state : "closed"
  readonly property var round: controller ? controller.round : null
  readonly property bool isMenu: screenState === "paused" || screenState === "game-over" || screenState === "ending"
  readonly property int menuCount: screenState === "paused" ? 4 : (screenState === "game-over" ? 3 : (screenState === "ending" ? 2 : 0))

  function optionLabel(index) {
    if (screenState === "paused") return ["RESUME", "RETRY ROUND", "QUIT TO TITLE", "CLOSE GAME"][index]
    if (screenState === "game-over") return ["RETRY ROUND", "QUIT TO TITLE", "CLOSE GAME"][index]
    if (screenState === "ending") return ["RETURN TO TITLE", "CLOSE GAME"][index]
    return ""
  }

  function activateMenu() {
    if (screenState === "paused") {
      if (menuSelection === 0) controller.resume()
      else if (menuSelection === 1) controller.retryRound()
      else if (menuSelection === 2) controller.showTitle()
      else closeRequested()
    } else if (screenState === "game-over") {
      if (menuSelection === 0) controller.retryRound()
      else if (menuSelection === 1) controller.showTitle()
      else closeRequested()
    } else if (screenState === "ending") {
      if (menuSelection === 0) controller.showTitle()
      else closeRequested()
    }
  }

  function handlePress(key) {
    if (key === Qt.Key_Up && isMenu) {
      menuSelection = (menuSelection - 1 + menuCount) % menuCount
      return true
    }
    if (key === Qt.Key_Down && isMenu) {
      menuSelection = (menuSelection + 1) % menuCount
      return true
    }
    if ((key === Qt.Key_Return || key === Qt.Key_Enter) && isMenu) {
      activateMenu()
      return true
    }
    if (key === Qt.Key_Space) {
      if (screenState === "title") controller.startCampaign()
      else if (screenState === "round-intro") {
        controller.state = "playing"
        controller.frameChanged()
      } else if (screenState === "round-clear") controller.nextRound()
      else if (screenState === "ending") controller.showTitle()
      else return false
      return true
    }
    return false
  }

  Connections {
    target: root.controller
    function onStateChanged() { root.menuSelection = 0 }
  }

  Rectangle {
    anchors.fill: parent
    visible: root.screenState !== "playing" && root.screenState !== "life-lost" && root.screenState !== "closed"
    color: Theme.background
  }

  Item {
    anchors.fill: parent
    visible: root.screenState === "title"

    Column {
      anchors.centerIn: parent
      width: parent.width * 0.78
      spacing: parent.height * 0.024

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "OMARCH PANIC"
        color: Theme.primary
        font.family: Theme.fontFamily; font.pixelSize: Math.max(44, root.height * 0.092); font.bold: true; font.letterSpacing: 4
        SequentialAnimation on opacity {
          running: root.screenState === "title"
          loops: Animation.Infinite
          NumberAnimation { to: 0.78; duration: 1250; easing.type: Easing.InOutSine }
          NumberAnimation { to: 1; duration: 1250; easing.type: Easing.InOutSine }
        }
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "$10M CELEBRATION GAME"
        color: Theme.muted
        font.family: Theme.fontFamily; font.pixelSize: Math.max(16, root.height * 0.026); font.bold: true; font.letterSpacing: 2
      }
      Rectangle { width: parent.width; height: 1; color: Theme.border }
      Item { width: 1; height: root.height * 0.05 }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "PRESS SPACE"
        color: Theme.signal
        font.family: Theme.fontFamily; font.pixelSize: Math.max(20, root.height * 0.035); font.bold: true; font.letterSpacing: 2
      }
      Item { width: 1; height: root.height * 0.025 }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "ARROWS · MOVE    HOLD SPACE · DRAW"
        color: Theme.primary
        font.family: Theme.fontFamily; font.pixelSize: Math.max(12, root.height * 0.019)
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "RELEASE SPACE · RETRACT    SPACE · RESUME"
        color: Theme.muted
        font.family: Theme.fontFamily; font.pixelSize: Math.max(12, root.height * 0.019)
      }
    }
  }

  Item {
    anchors.fill: parent
    visible: root.screenState === "round-intro" && !!root.round

    Column {
      anchors.centerIn: parent
      width: parent.width * 0.7
      spacing: parent.height * 0.018
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "ROUND " + String(root.controller.roundIndex + 1).padStart(2, "0")
        color: Theme.muted; font.family: Theme.fontFamily; font.pixelSize: Math.max(17, root.height * 0.028); font.bold: true; font.letterSpacing: 2
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.round ? root.round.name.toUpperCase() : ""
        color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: Math.max(34, root.height * 0.063); font.bold: true; font.letterSpacing: 2
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.round ? root.round.handle + " · " + root.round.organization : ""
        color: Theme.muted; font.family: Theme.fontFamily; font.pixelSize: Math.max(14, root.height * 0.023)
      }
      Text {
        objectName: "roundIntroBio"
        width: parent.width
        text: root.round ? root.round.bio : ""
        color: Theme.primary
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        font.family: Theme.fontFamily; font.pixelSize: Math.max(13, root.height * 0.020)
      }
      Item { width: 1; height: root.height * 0.035 }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "READY " + Math.max(1, Math.ceil((1500 - root.controller._stateElapsedMilliseconds) / 1000))
        color: Theme.signal; font.family: Theme.fontFamily; font.pixelSize: Math.max(22, root.height * 0.038); font.bold: true; font.letterSpacing: 3
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "SPACE · START"
        color: Theme.border; font.family: Theme.fontFamily; font.pixelSize: Math.max(11, root.height * 0.017)
      }
    }
  }

  Item {
    anchors.fill: parent
    visible: root.screenState === "round-clear" && !!root.round

    Image {
      id: clearPortrait
      anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
      width: parent.width * 0.52
      source: root.round ? Qt.resolvedUrl("../assets/portraits/" + root.round.portrait) : ""
      fillMode: Image.PreserveAspectCrop
      opacity: 0.56
    }
    Text {
      anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
      width: parent.width * 0.52
      visible: clearPortrait.status === Image.Error
      text: root.round ? root.round.name.toUpperCase() : "PATRON"
      color: Theme.primary
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
      wrapMode: Text.WordWrap
      font.family: Theme.fontFamily
      font.pixelSize: Math.max(18, root.height * 0.034)
      font.bold: true
    }
    Rectangle { anchors.fill: parent; color: "transparent"; border.color: Theme.border; border.width: 1 }
    Column {
      anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: parent.width * 0.07 }
      width: parent.width * 0.40
      spacing: parent.height * 0.016
      Text {
        text: "SECTOR " + String(root.controller.roundIndex + 1).padStart(2, "0") + " SECURED"
        color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: Math.max(24, root.height * 0.043); font.bold: true; font.letterSpacing: 1
        SequentialAnimation on opacity {
          running: root.screenState === "round-clear"; loops: Animation.Infinite
          NumberAnimation { to: 0.76; duration: 900 }
          NumberAnimation { to: 1; duration: 900 }
        }
      }
      Text { text: root.round ? root.round.name.toUpperCase() : ""; color: Theme.signal; font.family: Theme.fontFamily; font.pixelSize: Math.max(20, root.height * 0.032); font.bold: true }
      Text { text: root.round ? root.round.handle + " · " + root.round.organization : ""; color: Theme.muted; font.family: Theme.fontFamily; font.pixelSize: Math.max(13, root.height * 0.021) }
      Text {
        objectName: "roundClearBio"
        width: parent.width
        text: root.round ? root.round.bio : ""
        color: Theme.primary
        wrapMode: Text.WordWrap
        font.family: Theme.fontFamily; font.pixelSize: Math.max(12, root.height * 0.018)
      }
      Item { width: 1; height: root.height * 0.018 }
      Text { text: "CLAIMED " + Math.round(root.controller.claimRatio * 100) + "%"; color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: Math.max(17, root.height * 0.027); font.bold: true }
      Item { width: 1; height: root.height * 0.04 }
      Text { text: "SPACE · NEXT ROUND"; color: Theme.signal; font.family: Theme.fontFamily; font.pixelSize: Math.max(14, root.height * 0.023); font.bold: true }
    }
  }

  Item {
    anchors.fill: parent
    visible: root.screenState === "paused" || root.screenState === "game-over"
    Rectangle { anchors.fill: parent; color: Theme.background; opacity: 0.92 }
    Column {
      anchors.centerIn: parent
      width: parent.width * 0.58
      spacing: parent.height * 0.02
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.screenState === "paused" ? "PAUSED" : "GAME OVER"
        color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: Math.max(38, root.height * 0.068); font.bold: true; font.letterSpacing: 3
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.round ? "ROUND " + String(root.controller.roundIndex + 1).padStart(2, "0") + " · " + root.round.name.toUpperCase() : ""
        color: Theme.muted; font.family: Theme.fontFamily; font.pixelSize: Math.max(13, root.height * 0.021)
      }
      Item { width: 1; height: root.height * 0.035 }
      Repeater {
        model: root.menuCount
        Text {
          required property int index
          anchors.horizontalCenter: parent.horizontalCenter
          text: (index === root.menuSelection ? "◆ " : "  ") + root.optionLabel(index)
          color: index === root.menuSelection ? Theme.signal : Theme.muted
          font.family: Theme.fontFamily; font.pixelSize: Math.max(16, root.height * 0.026); font.bold: index === root.menuSelection
        }
      }
    }
  }

  Item {
    anchors.fill: parent
    visible: root.screenState === "ending"

    Text {
      id: endingHeading
      objectName: "endingHeading"
      anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: parent.height * 0.025 }
      text: "$10M COMPLETE"
      color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: Math.max(34, root.height * 0.059); font.bold: true; font.letterSpacing: 3
    }
    Grid {
      id: portraitGrid
      objectName: "endingPortraitGrid"
      anchors { top: endingHeading.bottom; horizontalCenter: parent.horizontalCenter; topMargin: parent.height * 0.018 }
      columns: 5
      spacing: parent.width * 0.009
      Repeater {
        model: RoundData.count()
        Item {
          id: endingTile
          required property int index
          width: root.width * 0.15
          height: root.height * 0.205
          property var patron: RoundData.at(index)
          Image {
            id: endingPortrait
            objectName: "endingPortrait" + endingTile.index
            anchors { fill: parent; bottomMargin: parent.height * 0.16 }
            source: Qt.resolvedUrl("../assets/portraits/" + parent.patron.portrait)
            fillMode: Image.PreserveAspectCrop
            opacity: 0.78
          }
          Text {
            objectName: "endingFallback" + endingTile.index
            anchors { fill: parent; bottomMargin: parent.height * 0.16; margins: parent.width * 0.05 }
            visible: endingPortrait.status === Image.Error
            text: parent.patron.name.toUpperCase()
            color: Theme.primary
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(8, root.height * 0.013)
            font.bold: true
          }
          Rectangle {
            anchors { fill: parent; bottomMargin: parent.height * 0.16 }
            color: "transparent"
            border.color: Theme.border
            border.width: 1
          }
          Text {
            objectName: "endingLabel" + endingTile.index
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            text: parent.patron.name === "DHH" ? "DHH" : parent.patron.name.split(" ").slice(-1)[0].toUpperCase()
            color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: Math.max(9, root.height * 0.014); font.bold: true
          }
        }
      }
    }
    Column {
      anchors { top: portraitGrid.bottom; horizontalCenter: parent.horizontalCenter; topMargin: parent.height * 0.016 }
      width: parent.width * 0.9
      spacing: parent.height * 0.008
      Text { objectName: "endingThanks"; anchors.horizontalCenter: parent.horizontalCenter; text: "THANK YOU, FOUNDING PATRONS"; color: Theme.signal; font.family: Theme.fontFamily; font.pixelSize: Math.max(15, root.height * 0.023); font.bold: true; font.letterSpacing: 1 }
      Text { objectName: "endingLineOne"; anchors.horizontalCenter: parent.horizontalCenter; text: "Ten people backed a freer, more personal future for computing."; color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: Math.max(11, root.height * 0.017) }
      Text { objectName: "endingLineTwo"; anchors.horizontalCenter: parent.horizontalCenter; text: "May their support help Linux grow bolder, more beautiful, and more open."; color: Theme.muted; font.family: Theme.fontFamily; font.pixelSize: Math.max(11, root.height * 0.017) }
      Text { objectName: "endingCallToAction"; anchors.horizontalCenter: parent.horizontalCenter; text: "THE NEXT DESKTOP IS OURS TO BUILD."; color: Theme.signal; font.family: Theme.fontFamily; font.pixelSize: Math.max(13, root.height * 0.020); font.bold: true }
      Text { objectName: "endingUrl"; enabled: false; anchors.horizontalCenter: parent.horizontalCenter; text: "omarchy.org/news/2026/08/omacom-foundation-funding-hits-10m/"; color: Theme.muted; font.family: Theme.fontFamily; font.pixelSize: Math.max(9, root.height * 0.014) }
      Item { width: 1; height: root.height * 0.004 }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: root.width * 0.035
        Repeater {
          model: root.menuCount
          Text {
            required property int index
            text: (index === root.menuSelection ? "◆ " : "") + root.optionLabel(index)
            color: index === root.menuSelection ? Theme.signal : Theme.muted
            font.family: Theme.fontFamily; font.pixelSize: Math.max(10, root.height * 0.016); font.bold: index === root.menuSelection
          }
        }
      }
    }
  }

  Rectangle {
    anchors.fill: parent
    visible: root.screenState === "life-lost"
    color: Theme.background
    opacity: 0.90
    Text {
      anchors.centerIn: parent
      text: "SIGNAL LOST · LIFE " + "◆".repeat(Math.max(0, root.controller.lives))
      color: Theme.signal; font.family: Theme.fontFamily; font.pixelSize: Math.max(22, root.height * 0.038); font.bold: true; font.letterSpacing: 2
    }
  }
}
