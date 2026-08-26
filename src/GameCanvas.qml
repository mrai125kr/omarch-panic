import QtQuick
import "."
import "BoardEngine.js" as BoardEngine

Item {
  id: root

  required property var controller
  readonly property var board: controller ? controller.board : null
  readonly property string portraitSource: controller && controller.round
    ? Qt.resolvedUrl("../assets/portraits/" + controller.round.portrait) : ""
  readonly property string patronName: controller && controller.round ? controller.round.name : "PATRON"
  readonly property bool showPatronBio: controller && controller.state === "playing"
    && controller.claimRatio > 0 && board && board.mode !== "retracting"
  readonly property real playerVisualCells: 2.0
  readonly property real playfieldTopMargin: root.height * 0.115
  property string loadedPortrait: ""
  property bool portraitFailed: false
  property int _frameRevision: 0
  property var _cachedBoard: null
  property real _cachedClaimRatio: -1
  property var _claimedSpans: []
  property var _unclaimedSpans: []
  property var _boundarySegments: []

  function staticLayerDirty(cachedBoard, cachedClaimRatio, nextBoard, nextClaimRatio) {
    return cachedBoard !== nextBoard || cachedClaimRatio !== nextClaimRatio
  }

  function ensureTopology(boardValue) {
    if (!boardValue) return
    if (!staticLayerDirty(_cachedBoard, _cachedClaimRatio,
        boardValue, controller.claimRatio)) return
    const claimedSpans = []
    const unclaimedSpans = []
    const boundarySegments = []
    const width = boardValue.width
    const height = boardValue.height
    const claimed = 1
    function cellAt(x, y) {
      if (x < 0 || y < 0 || x >= width || y >= height) return -1
      return boardValue.cells[y * width + x]
    }
    for (let y = 0; y < height; y++) {
      let spanStart = 0
      let spanClaimed = cellAt(0, y) === claimed
      for (let x = 0; x < width; x++) {
        const isClaimed = cellAt(x, y) === claimed
        if (isClaimed !== spanClaimed) {
          const spans = spanClaimed ? claimedSpans : unclaimedSpans
          spans.push([spanStart, y, x - spanStart])
          spanStart = x
          spanClaimed = isClaimed
        }
        if (isClaimed) {
          if (cellAt(x - 1, y) !== claimed) boundarySegments.push([x, y, x, y + 1])
          if (cellAt(x, y - 1) !== claimed) boundarySegments.push([x, y, x + 1, y])
          if (cellAt(x + 1, y) !== claimed) boundarySegments.push([x + 1, y, x + 1, y + 1])
          if (cellAt(x, y + 1) !== claimed) boundarySegments.push([x, y + 1, x + 1, y + 1])
        }
      }
      const spans = spanClaimed ? claimedSpans : unclaimedSpans
      spans.push([spanStart, y, width - spanStart])
    }
    _cachedBoard = boardValue
    _cachedClaimRatio = controller.claimRatio
    _claimedSpans = claimedSpans
    _unclaimedSpans = unclaimedSpans
    _boundarySegments = boundarySegments
  }

  function twoDigits(value) { return String(Math.max(0, Math.floor(value))).padStart(2, "0") }
  function timeText(seconds) {
    const whole = Math.max(0, Math.ceil(seconds))
    return twoDigits(whole / 60) + ":" + twoDigits(whole % 60)
  }
  function renderedPlayer(boardValue) {
    if (controller && controller.presentationPosition)
      return controller.presentationPosition
    return BoardEngine.playerPosition(boardValue)
  }
  function boundaryContourAnchor(boardValue, point) {
    return boardValue && point
      ? BoardEngine.boundaryContourAnchor(boardValue, point) : point
  }
  function displayedPlayer(boardValue) {
    const position = renderedPlayer(boardValue)
    if (!boardValue || !position || boardValue.mode !== "boundary")
      return position
    const boundaryMotion = boardValue.motion && boardValue.motion.kind === "boundary"
      ? boardValue.motion : boardValue.lastBoundaryMotion
    if (boundaryMotion) {
      const from = boundaryMotion.from
      const to = boundaryMotion.to
      const deltaX = to.x - from.x
      const deltaY = to.y - from.y
      const lengthSquared = deltaX * deltaX + deltaY * deltaY
      const progress = lengthSquared > 0
        ? Math.max(0, Math.min(1, ((position.x - from.x) * deltaX +
          (position.y - from.y) * deltaY) / lengthSquared)) : 0
      const fromAnchor = boundaryContourAnchor(boardValue, from)
      const toAnchor = boundaryContourAnchor(boardValue, to)
      return {
        x: fromAnchor.x + (toAnchor.x - fromAnchor.x) * progress,
        y: fromAnchor.y + (toAnchor.y - fromAnchor.y) * progress
      }
    }
    const roundedX = Math.round(position.x)
    const roundedY = Math.round(position.y)
    const fractionX = position.x - Math.floor(position.x)
    const fractionY = position.y - Math.floor(position.y)
    if (fractionX > 0.0001 && fractionY < 0.0001) {
      const left = boundaryContourAnchor(boardValue,
        { x: Math.floor(position.x), y: roundedY })
      const right = boundaryContourAnchor(boardValue,
        { x: Math.ceil(position.x), y: roundedY })
      return {
        x: left.x + (right.x - left.x) * fractionX,
        y: left.y + (right.y - left.y) * fractionX
      }
    }
    if (fractionY > 0.0001 && fractionX < 0.0001) {
      const top = boundaryContourAnchor(boardValue,
        { x: roundedX, y: Math.floor(position.y) })
      const bottom = boundaryContourAnchor(boardValue,
        { x: roundedX, y: Math.ceil(position.y) })
      return {
        x: top.x + (bottom.x - top.x) * fractionY,
        y: top.y + (bottom.y - top.y) * fractionY
      }
    }
    return boundaryContourAnchor(boardValue, { x: roundedX, y: roundedY })
  }
  function partialTrail(boardValue) {
    if (!boardValue || !boardValue.motion || boardValue.motion.kind !== "draw")
      return null
    return {
      origin: boardValue.motion.from,
      endpoint: renderedPlayer(boardValue)
    }
  }
  function projectileVisual(shot) {
    const visuals = {
      "aimed": "arrow", "spread": "spread", "cross": "cross",
      "homing": "homing", "slow-field": "field", "x": "x"
    }
    return visuals[shot && shot.kind] || "arrow"
  }
  function effectHudText(effects) {
    const values = effects || ({})
    const entries = [
      ["ENEMY SLOW", values.enemySlowMs], ["FREEZE", values.enemyFreezeMs],
      ["SPEED", values.playerSpeedMs], ["PLAYER SLOW", values.playerSlowMs]
    ]
    const labels = []
    for (let index = 0; index < entries.length; index++) {
      const milliseconds = Number(entries[index][1]) || 0
      if (milliseconds > 0)
        labels.push(entries[index][0] + " " + Math.max(0.1, milliseconds / 1000).toFixed(1) + "s")
    }
    return labels.join("  ·  ")
  }
  function telegraphPresentation(target, kind, revision) {
    if (!target || !kind) return null
    return {
      x: target.x,
      y: target.y,
      label: String(kind).replace(/-/g, " ").toUpperCase(),
      pulse: 0.55 + 0.45 * Math.sin(Number(revision || 0) * 0.35)
    }
  }
  function telegraphPixelLayout(targetX, targetY, radius, labelWidth,
      labelHeight, canvasWidth, canvasHeight) {
    const crossExtent = radius * 1.32
    const centerX = Math.max(crossExtent,
      Math.min(canvasWidth - crossExtent, targetX))
    const centerY = Math.max(crossExtent,
      Math.min(canvasHeight - crossExtent, targetY))
    const crossLeft = centerX - crossExtent
    const crossRight = centerX + crossExtent
    const crossTop = centerY - crossExtent
    const crossBottom = centerY + crossExtent
    const safeLabelWidth = Math.min(canvasWidth, Math.max(0, labelWidth))
    const safeLabelHeight = Math.min(canvasHeight, Math.max(0, labelHeight))
    const labelHalfWidth = safeLabelWidth / 2
    const labelX = Math.max(labelHalfWidth,
      Math.min(canvasWidth - labelHalfWidth, centerX))
    const labelGap = Math.max(4, radius * 0.30)
    const aboveTop = crossTop - labelGap - safeLabelHeight
    const labelBelow = aboveTop < 0
    const labelTop = labelBelow
      ? Math.min(canvasHeight - safeLabelHeight, crossBottom + labelGap)
      : aboveTop
    return {
      centerX: centerX, centerY: centerY,
      crossLeft: crossLeft, crossRight: crossRight,
      crossTop: crossTop, crossBottom: crossBottom,
      labelX: labelX, labelY: labelTop,
      labelLeft: labelX - labelHalfWidth,
      labelRight: labelX + labelHalfWidth,
      labelTop: labelTop, labelBottom: labelTop + safeLabelHeight,
      labelBelow: labelBelow
    }
  }
  function loadPortrait() {
    portraitFailed = false
    if (!portraitSource) {
      loadedPortrait = ""
      staticCanvas.requestPaint()
      return
    }
    loadedPortrait = portraitSource
    staticCanvas.loadImage(loadedPortrait)
  }

  function requestThemePaints() {
    staticCanvas.requestPaint()
    dynamicCanvas.requestPaint()
  }

  onBoardChanged: {
    staticCanvas.requestPaint()
    dynamicCanvas.requestPaint()
  }

  onPortraitSourceChanged: loadPortrait()
  Component.onCompleted: loadPortrait()

  Connections {
    target: root.controller
    function onFrameChanged() {
      root._frameRevision++
      if (root.staticLayerDirty(root._cachedBoard, root._cachedClaimRatio,
          root.board, root.controller.claimRatio))
        staticCanvas.requestPaint()
      dynamicCanvas.requestPaint()
    }
  }

  Connections {
    target: Theme
    function onBackgroundChanged() { root.requestThemePaints() }
    function onPrimaryChanged() { root.requestThemePaints() }
    function onSignalChanged() { root.requestThemePaints() }
    function onUrgentChanged() { root.requestThemePaints() }
    function onMutedChanged() { root.requestThemePaints() }
    function onBorderChanged() { root.requestThemePaints() }
    function onTextureChanged() { root.requestThemePaints() }
  }

  Rectangle {
    anchors.fill: parent
    color: Theme.background
  }

  Text {
    id: effectHud
    objectName: "effectHud"
    anchors { horizontalCenter: parent.horizontalCenter; top: hud.bottom; topMargin: root.height * 0.008 }
    z: dynamicCanvas.z + 2
    text: {
      const revision = root._frameRevision
      return root.effectHudText(root.controller ? root.controller.activeEffects : null)
    }
    visible: text.length > 0
    color: Theme.signal
    style: Text.Outline
    styleColor: Theme.background
    font.family: Theme.fontFamily
    font.pixelSize: Math.max(10, root.height * 0.019)
    font.bold: true
  }

  Row {
    id: hud
    anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: root.width * 0.12; rightMargin: root.width * 0.12; topMargin: root.height * 0.022 }
    height: root.height * 0.048
    spacing: 0
    visible: !!root.board

    Text {
      width: parent.width * 0.38
      text: "R" + root.twoDigits(root.controller.roundIndex + 1) + " · " + root.patronName.toUpperCase()
      color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: Math.max(12, root.height * 0.026); font.bold: true
    }
    Text {
      width: parent.width * 0.20
      horizontalAlignment: Text.AlignHCenter
      text: "CLAIM " + Math.round(root.controller.claimRatio * 100) + "%"
      color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: Math.max(12, root.height * 0.026); font.bold: true
    }
    Text {
      width: parent.width * 0.20
      horizontalAlignment: Text.AlignHCenter
      text: "TIME " + root.timeText(root.controller.secondsRemaining)
      color: root.controller.hudWarning ? Theme.urgent : Theme.primary
      font.family: Theme.fontFamily; font.pixelSize: Math.max(12, root.height * 0.026); font.bold: true
    }
    Text {
      width: parent.width * 0.22
      horizontalAlignment: Text.AlignRight
      text: "LIFE " + "◆".repeat(Math.max(0, root.controller.lives))
      color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: Math.max(12, root.height * 0.026); font.bold: true
    }
  }

  Rectangle {
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: root.height * 0.024 }
    width: hintText.implicitWidth + root.width * 0.045
    height: hintText.implicitHeight + root.height * 0.018
    color: Theme.background
    border.color: Theme.muted
    border.width: 1
    visible: root.controller && root.controller.showControlHint && root.controller.state === "playing"
      && root.controller.claimRatio <= 0
    Text {
      id: hintText
      anchors.centerIn: parent
      text: "ARROWS · MOVE    HOLD SPACE · DRAW\nRELEASE SPACE · RETRACT    SPACE · RESUME"
      horizontalAlignment: Text.AlignHCenter
      color: Theme.signal
      font.family: Theme.fontFamily; font.pixelSize: Math.max(11, root.height * 0.019); font.bold: true
    }
  }

  Rectangle {
    anchors { left: parent.left; right: parent.right; top: hud.bottom; leftMargin: root.width * 0.12; rightMargin: root.width * 0.12 }
    height: 1
    color: Theme.muted
    visible: hud.visible
  }

  Canvas {
    id: staticCanvas
    objectName: "staticCanvas"
    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; leftMargin: root.width * 0.095; rightMargin: root.width * 0.095; topMargin: root.playfieldTopMargin; bottomMargin: root.height * 0.09 }
    renderStrategy: Canvas.Cooperative

    onImageLoaded: {
      root.portraitFailed = false
      requestPaint()
    }

    onPaint: {
      const context = getContext("2d")
      const boardValue = root.board
      context.save()
      context.fillStyle = Theme.background
      context.fillRect(0, 0, width, height)
      if (!boardValue) {
        context.restore()
        return
      }
      root.ensureTopology(boardValue)

      const cellWidth = width / boardValue.width
      const cellHeight = height / boardValue.height
      const claimed = 1

      context.save()
      context.beginPath()
      for (let claimedIndex = 0; claimedIndex < root._claimedSpans.length; claimedIndex++) {
        const claimedSpan = root._claimedSpans[claimedIndex]
        context.rect(claimedSpan[0] * cellWidth, claimedSpan[1] * cellHeight, claimedSpan[2] * cellWidth + 0.5, cellHeight + 0.5)
      }
      context.clip()
      if (root.loadedPortrait && staticCanvas.isImageLoaded(root.loadedPortrait)) {
        context.globalAlpha = 0.76
        context.drawImage(root.loadedPortrait, 0, 0, width, height)
        context.globalAlpha = 0.12
        context.fillStyle = Theme.primary
        context.fillRect(0, 0, width, height)
        context.globalAlpha = 0.11
        context.fillStyle = Theme.background
        for (let scan = 0; scan < height; scan += Math.max(3, cellHeight * 0.52))
          context.fillRect(0, scan, width, 1)
        context.globalAlpha = 1
      } else {
        if (root.loadedPortrait && staticCanvas.isImageError(root.loadedPortrait)) root.portraitFailed = true
        context.fillStyle = Theme.texture
        context.fillRect(0, 0, width, height)
        context.fillStyle = Theme.primary
        context.font = "bold " + Math.max(20, Math.floor(height * 0.065)) + "px " + Theme.fontFamily
        context.textAlign = "center"
        context.textBaseline = "middle"
        context.fillText(root.patronName.toUpperCase(), width / 2, height / 2)
      }
      context.restore()

      context.save()
      context.beginPath()
      for (let textureIndex = 0; textureIndex < root._unclaimedSpans.length; textureIndex++) {
        const textureSpan = root._unclaimedSpans[textureIndex]
        context.rect(textureSpan[0] * cellWidth, textureSpan[1] * cellHeight, textureSpan[2] * cellWidth + 0.5, cellHeight + 0.5)
      }
      context.clip()
      context.strokeStyle = Theme.border
      context.lineWidth = 1
      context.globalAlpha = 0.58
      const diagonalStep = Math.max(7, cellWidth * 1.5)
      for (let offset = -height; offset < width + height; offset += diagonalStep) {
        context.beginPath()
        context.moveTo(offset, height)
        context.lineTo(offset + height, 0)
        context.stroke()
      }
      context.restore()
      context.globalAlpha = 1
      context.strokeStyle = Theme.muted
      context.lineWidth = Math.max(1, Math.min(cellWidth, cellHeight) * 0.23)
      context.beginPath()
      for (let boundaryIndex = 0; boundaryIndex < root._boundarySegments.length; boundaryIndex++) {
        const segment = root._boundarySegments[boundaryIndex]
        context.moveTo(segment[0] * cellWidth, segment[1] * cellHeight)
        context.lineTo(segment[2] * cellWidth, segment[3] * cellHeight)
      }
      context.stroke()
      context.restore()
    }
  }

  Canvas {
    id: dynamicCanvas
    objectName: "dynamicCanvas"
    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; leftMargin: root.width * 0.095; rightMargin: root.width * 0.095; topMargin: root.playfieldTopMargin; bottomMargin: root.height * 0.09 }
    renderStrategy: Canvas.Cooperative
    z: staticCanvas.z + 1

    onPaint: {
      const context = getContext("2d")
      const boardValue = root.board
      context.clearRect(0, 0, width, height)
      if (!boardValue) return
      context.save()
      const cellWidth = width / boardValue.width
      const cellHeight = height / boardValue.height

      const retracting = boardValue.mode === "retracting"
      context.fillStyle = retracting ? Theme.signal : Theme.primary
      context.shadowColor = Theme.primary
      context.shadowBlur = retracting ? 13 : 7
      for (let trailIndex = 0; trailIndex < boardValue.trail.length; trailIndex++) {
        const trailPoint = boardValue.trail[trailIndex]
        context.fillRect(trailPoint.x * cellWidth, trailPoint.y * cellHeight,
          cellWidth + 0.5, cellHeight + 0.5)
      }
      const partial = root.partialTrail(boardValue)
      if (partial) {
        context.strokeStyle = context.fillStyle
        context.lineWidth = Math.max(1, Math.min(cellWidth, cellHeight))
        context.lineCap = "square"
        context.beginPath()
        context.moveTo((partial.origin.x + 0.5) * cellWidth,
          (partial.origin.y + 0.5) * cellHeight)
        context.lineTo((partial.endpoint.x + 0.5) * cellWidth,
          (partial.endpoint.y + 0.5) * cellHeight)
        context.stroke()
      }
      context.shadowBlur = 0

      function polygon(centerX, centerY, radius, sides, rotation) {
        context.beginPath()
        for (let vertex = 0; vertex < sides; vertex++) {
          const angle = rotation + vertex * Math.PI * 2 / sides
          const x = centerX + Math.cos(angle) * radius
          const y = centerY + Math.sin(angle) * radius
          if (vertex === 0) context.moveTo(x, y)
          else context.lineTo(x, y)
        }
        context.closePath()
      }

      const effects = root.controller.activeEffects || ({})
      const boss = root.controller.boss
      if (boss) {
        const bossX = (boss.x + 0.5) * cellWidth
        const bossY = (boss.y + 0.5) * cellHeight
        const bossRadius = Math.max(8, Math.min(cellWidth, cellHeight) * 1.75)
        const bossRotation = root._frameRevision * 0.045
        context.strokeStyle = effects.enemyFreezeMs > 0 ? Theme.signal
          : (effects.enemySlowMs > 0 ? Theme.urgent : Theme.primary)
        context.lineWidth = Math.max(2, bossRadius * 0.18)
        context.shadowColor = context.strokeStyle
        context.shadowBlur = 10
        polygon(bossX, bossY, bossRadius, 8, bossRotation)
        context.stroke()
        polygon(bossX, bossY, bossRadius * 0.56, 8, -bossRotation)
        context.stroke()
        context.shadowBlur = 0
      }

      const minors = root.controller.minorEnemies || []
      for (let minorIndex = 0; minorIndex < minors.length; minorIndex++) {
        const minor = minors[minorIndex]
        const minorX = (minor.x + 0.5) * cellWidth
        const minorY = (minor.y + 0.5) * cellHeight
        const minorRadius = Math.max(5, Math.min(cellWidth, cellHeight) * 0.92)
        context.fillStyle = Theme.primary
        polygon(minorX, minorY, minorRadius, 3 + minorIndex % 3,
          root._frameRevision * -0.06 + minorIndex)
        context.fill()
        context.strokeStyle = Theme.background
        context.lineWidth = Math.max(1, minorRadius * 0.12)
        context.stroke()
      }

      const telegraph = root.telegraphPresentation(root.controller.telegraphTarget,
        root.controller.telegraphKind, root._frameRevision)
      if (telegraph) {
        const targetX = (telegraph.x + 0.5) * cellWidth
        const targetY = (telegraph.y + 0.5) * cellHeight
        const radius = Math.max(9, Math.min(cellWidth, cellHeight) * (1.2 + telegraph.pulse * 0.7))
        const labelFontSize = Math.max(10, Math.floor(radius * 0.72))
        context.save()
        context.globalAlpha = 0.62 + telegraph.pulse * 0.30
        context.strokeStyle = Theme.urgent
        context.fillStyle = Theme.urgent
        context.lineWidth = Math.max(2, radius * 0.12)
        context.font = "bold " + labelFontSize + "px " + Theme.fontFamily
        const measuredLabel = context.measureText(telegraph.label)
        const labelWidth = measuredLabel && measuredLabel.width
          ? measuredLabel.width : telegraph.label.length * labelFontSize * 0.65
        const layout = root.telegraphPixelLayout(targetX, targetY, radius,
          labelWidth, labelFontSize * 1.2, width, height)
        context.setLineDash([radius * 0.35, radius * 0.24])
        if (boss) {
          context.beginPath()
          context.moveTo((boss.x + 0.5) * cellWidth, (boss.y + 0.5) * cellHeight)
          context.lineTo(layout.centerX, layout.centerY)
          context.stroke()
        }
        context.beginPath()
        context.arc(layout.centerX, layout.centerY, radius, 0, Math.PI * 2)
        context.stroke()
        context.setLineDash([])
        context.beginPath()
        context.moveTo(layout.centerX - radius * 1.25, layout.centerY)
        context.lineTo(layout.centerX + radius * 1.25, layout.centerY)
        context.moveTo(layout.centerX, layout.centerY - radius * 1.25)
        context.lineTo(layout.centerX, layout.centerY + radius * 1.25)
        context.stroke()
        context.textAlign = "center"
        context.textBaseline = "top"
        context.fillText(telegraph.label, layout.labelX, layout.labelY)
        context.restore()
      }

      const projectiles = root.controller.projectiles || []
      for (let projectileIndex = 0; projectileIndex < projectiles.length; projectileIndex++) {
        const shot = projectiles[projectileIndex]
        const visual = root.projectileVisual(shot)
        const shotX = (shot.x + 0.5) * cellWidth
        const shotY = (shot.y + 0.5) * cellHeight
        const shotRadius = Math.max(3, Math.min(cellWidth, cellHeight) * 0.52)
        context.fillStyle = Theme.urgent
        context.strokeStyle = Theme.urgent
        context.lineWidth = Math.max(1, shotRadius * 0.22)
        if (visual === "field") {
          const fieldRadius = Math.max(shotRadius * 2, (shot.radius || 2.5) * Math.min(cellWidth, cellHeight))
          context.globalAlpha = 0.24
          context.beginPath(); context.arc(shotX, shotY, fieldRadius, 0, Math.PI * 2); context.fill()
          context.globalAlpha = 1
          context.beginPath(); context.arc(shotX, shotY, fieldRadius, 0, Math.PI * 2); context.stroke()
        } else if (visual === "cross") {
          context.fillRect(shotX - shotRadius * 0.35, shotY - shotRadius,
            shotRadius * 0.7, shotRadius * 2)
          context.fillRect(shotX - shotRadius, shotY - shotRadius * 0.35,
            shotRadius * 2, shotRadius * 0.7)
        } else if (visual === "x") {
          polygon(shotX, shotY, shotRadius * 1.25, 4, Math.PI / 4)
          context.fill()
        } else if (visual === "homing") {
          polygon(shotX, shotY, shotRadius * 1.25, 6, root._frameRevision * 0.08)
          context.stroke()
          context.beginPath(); context.arc(shotX, shotY, shotRadius * 0.42, 0, Math.PI * 2); context.fill()
        } else {
          const heading = Math.atan2(shot.vy || 0, shot.vx || 1)
          polygon(shotX, shotY, shotRadius * 1.35,
            visual === "spread" ? 4 : 3, heading)
          context.fill()
        }
      }

      const item = root.controller.fieldItem
      if (item) {
        const itemLabels = {
          "time": "+10",
          "enemy-slow": "SLOW",
          "enemy-freeze": "FREEZE",
          "player-speed": "SPEED"
        }
        const itemX = (item.x + 0.5) * cellWidth
        const itemY = (item.y + 0.5) * cellHeight
        const label = itemLabels[item.kind] || "ITEM"
        context.fillStyle = Theme.signal
        context.strokeStyle = Theme.background
        context.lineWidth = 3
        context.textAlign = "center"
        context.textBaseline = "middle"
        context.font = "bold " + Math.max(9, Math.floor(Math.min(cellWidth, cellHeight) * 0.82))
          + "px " + Theme.fontFamily
        context.strokeText(label, itemX, itemY)
        context.fillText(label, itemX, itemY)
      }
      context.restore()
    }
  }

  Item {
    id: playerPlayfieldClip
    objectName: "playerPlayfieldClip"
    anchors.fill: dynamicCanvas
    clip: true
    visible: !!root.board
    z: dynamicCanvas.z + 1

    Rectangle {
      id: playerAvatarFrame
      objectName: "playerAvatarFrame"
      property url avatarSource: Qt.resolvedUrl("../assets/portraits/dhh.png")
      width: root.board ? playerPlayfieldClip.width / Math.max(1, root.board.width) * root.playerVisualCells : 0
      height: width
      radius: width / 2
      clip: true
      border.width: Math.max(1, width * 0.10)
      border.color: root.board && (root.board.mode === "retracting"
        || (root.controller.activeEffects && root.controller.activeEffects.playerSlowMs > 0))
        ? Theme.urgent : Theme.signal
      x: {
        const revision = root._frameRevision
        if (!root.board) return 0
        const position = root.displayedPlayer(root.board)
        return (position.x + 0.5) * playerPlayfieldClip.width / root.board.width - width / 2
      }
      y: {
        const revision = root._frameRevision
        if (!root.board) return 0
        const position = root.displayedPlayer(root.board)
        return (position.y + 0.5) * playerPlayfieldClip.height / root.board.height - height / 2
      }

      Image {
        anchors.fill: parent
        source: parent.avatarSource
        fillMode: Image.PreserveAspectCrop
      }
    }
  }

  Rectangle {
    objectName: "gameplayBioPanel"
    anchors {
      horizontalCenter: parent.horizontalCenter
      top: dynamicCanvas.bottom
      bottom: parent.bottom
      topMargin: root.height * 0.006
      bottomMargin: root.height * 0.010
    }
    width: root.width * 0.76
    color: Theme.background
    border.color: Theme.muted
    border.width: 1
    visible: root.showPatronBio

    Column {
      anchors { fill: parent; leftMargin: root.width * 0.015; rightMargin: root.width * 0.015; topMargin: root.height * 0.006; bottomMargin: root.height * 0.006 }
      spacing: root.height * 0.003
      Text {
        objectName: "gameplayBioName"
        width: parent.width
        text: root.controller && root.controller.round
          ? root.controller.round.name.toUpperCase() + " · " + root.controller.round.organization : ""
        color: Theme.signal
        elide: Text.ElideRight
        font.family: Theme.fontFamily; font.pixelSize: Math.max(11, root.height * 0.017); font.bold: true
      }
      Text {
        objectName: "gameplayBioText"
        width: parent.width
        text: root.controller && root.controller.round ? root.controller.round.bio : ""
        color: Theme.primary
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
        font.family: Theme.fontFamily; font.pixelSize: Math.max(10, root.height * 0.015)
      }
    }
  }

  Rectangle {
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: root.height * 0.024 }
    width: retractLabel.implicitWidth + root.width * 0.045
    height: retractLabel.implicitHeight + root.height * 0.018
    color: Theme.background
    border.color: Theme.muted
    border.width: 1
    visible: root.board && root.board.mode === "retracting"
    Text {
      id: retractLabel
      anchors.centerIn: parent
      text: "SPACE RELEASED · RETRACTING ×1.5"
      color: Theme.signal
      font.family: Theme.fontFamily; font.pixelSize: Math.max(11, root.height * 0.022); font.bold: true
    }
  }
}
