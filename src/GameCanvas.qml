pragma ComponentBehavior: Bound
import QtQuick
import QtQml.Models
import QtQuick.Shapes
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
  property int _cachedTopologyRevision: -1
  property var _claimedSpans: []
  property var _unclaimedSpans: []
  property var _boundarySegments: []
  property var _trailGeometryCache: ({
    board: null, key: "", segments: [], buildCount: 0
  })
  property bool _bossRenderVisible: false
  property real _bossRenderX: 0
  property real _bossRenderY: 0
  property real _enemySlowRenderMs: 0
  property real _enemyFreezeRenderMs: 0
  property real _playerSpeedRenderMs: 0
  property real _playerSlowRenderMs: 0
  property string _fieldItemRenderKind: ""
  property real _fieldItemRenderX: 0
  property real _fieldItemRenderY: 0

  function staticLayerDirty(cachedBoard, cachedClaimRatio, cachedTopologyRevision,
      nextBoard, nextClaimRatio, nextTopologyRevision) {
    return cachedBoard !== nextBoard || cachedClaimRatio !== nextClaimRatio
      || cachedTopologyRevision !== nextTopologyRevision
  }

  function ensureTopology(boardValue) {
    if (!boardValue) return
    const topologyRevision = Number(boardValue.topologyRevision) || 0
    if (!staticLayerDirty(_cachedBoard, _cachedClaimRatio,
        _cachedTopologyRevision, boardValue, controller.claimRatio,
        topologyRevision)) return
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
      }
      const spans = spanClaimed ? claimedSpans : unclaimedSpans
      spans.push([spanStart, y, width - spanStart])
    }
    const contourSegments = boardValue.contour && boardValue.contour.segments
      ? boardValue.contour.segments : []
    for (let index = 0; index < contourSegments.length; index++) {
      const segment = contourSegments[index]
      boundarySegments.push([segment.x1, segment.y1, segment.x2, segment.y2])
    }
    _cachedBoard = boardValue
    _cachedClaimRatio = controller.claimRatio
    _cachedTopologyRevision = topologyRevision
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
  function displayedPlayer(boardValue) {
    return renderedPlayer(boardValue)
  }
  function trailGeometryKey(boardValue) {
    const motion = boardValue && boardValue.motion
    const connector = boardValue && boardValue.connector
    const start = connector && connector.start
    function pointKey(point) {
      return point ? Number(point.x) + "," + Number(point.y) : "-"
    }
    return [boardValue ? boardValue.mode : "",
      Number(boardValue && boardValue.trailRevision) || 0,
      boardValue && boardValue.trail ? boardValue.trail.length : 0,
      motion ? motion.kind : "", motion ? pointKey(motion.from) : "-",
      motion ? pointKey(motion.to) : "-", motion ? pointKey(motion.cell) : "-",
      start ? pointKey(start.from) : "-", start ? pointKey(start.to) : "-"
    ].join("|")
  }
  function ensureTrailGeometry(boardValue) {
    const cache = _trailGeometryCache
    if (!boardValue || !boardValue.connector || !boardValue.connector.start) {
      if (cache.board !== boardValue || cache.key !== ""
          || cache.segments.length > 0) {
        cache.board = boardValue
        cache.key = ""
        cache.segments = []
      }
      return
    }
    const geometryKey = trailGeometryKey(boardValue)
    if (cache.board !== boardValue || cache.key !== geometryKey) {
      cache.board = boardValue
      cache.key = geometryKey
      cache.segments = BoardEngine.compressedActiveTrailSegments(
        boardValue, BoardEngine.playerPosition(boardValue))
      cache.buildCount++
    }
  }
  function refreshTrailLayer() {
    ensureTrailGeometry(root.board)
    if (trailLayer.segments !== _trailGeometryCache.segments)
      trailLayer.segments = _trailGeometryCache.segments
  }
  function renderTrailSegments(boardValue) {
    ensureTrailGeometry(boardValue)
    const cache = _trailGeometryCache
    if (cache.segments.length === 0) return []
    const endpoint = displayedPlayer(boardValue)
    if (!endpoint) return cache.segments
    const segments = cache.segments.slice()
    const lastIndex = segments.length - 1
    const last = segments[lastIndex]
    segments[lastIndex] = {
      x1: last.x1, y1: last.y1,
      x2: endpoint.x, y2: endpoint.y
    }
    return segments
  }
  function setRenderRole(model, index, role, value) {
    if (model.get(index)[role] !== value) model.setProperty(index, role, value)
  }
  function syncMinorRenderModel(minors) {
    while (minorRenderModel.count > minors.length)
      minorRenderModel.remove(minorRenderModel.count - 1)
    while (minorRenderModel.count < minors.length)
      minorRenderModel.append({ entityKind: "", entityX: 0, entityY: 0 })
    for (let index = 0; index < minors.length; index++) {
      const enemy = minors[index]
      setRenderRole(minorRenderModel, index, "entityKind",
        enemy ? String(enemy.kind || "minor") : "")
      setRenderRole(minorRenderModel, index, "entityX",
        enemy ? Number(enemy.x) || 0 : 0)
      setRenderRole(minorRenderModel, index, "entityY",
        enemy ? Number(enemy.y) || 0 : 0)
    }
  }
  function syncProjectileRenderModel(shots) {
    while (projectileRenderModel.count > shots.length)
      projectileRenderModel.remove(projectileRenderModel.count - 1)
    while (projectileRenderModel.count < shots.length)
      projectileRenderModel.append({
        shotKind: "", shotX: 0, shotY: 0,
        shotVx: 0, shotVy: 0, shotRadius: 0
      })
    for (let index = 0; index < shots.length; index++) {
      const shot = shots[index]
      setRenderRole(projectileRenderModel, index, "shotKind",
        shot ? String(shot.kind || "") : "")
      setRenderRole(projectileRenderModel, index, "shotX",
        shot ? Number(shot.x) || 0 : 0)
      setRenderRole(projectileRenderModel, index, "shotY",
        shot ? Number(shot.y) || 0 : 0)
      setRenderRole(projectileRenderModel, index, "shotVx",
        shot ? Number(shot.vx) || 0 : 0)
      setRenderRole(projectileRenderModel, index, "shotVy",
        shot ? Number(shot.vy) || 0 : 0)
      setRenderRole(projectileRenderModel, index, "shotRadius",
        shot ? Number(shot.radius) || 0 : 0)
    }
  }
  function refreshDynamicModels() {
    const boss = controller ? controller.boss : null
    _bossRenderVisible = !!boss
    _bossRenderX = boss ? Number(boss.x) || 0 : 0
    _bossRenderY = boss ? Number(boss.y) || 0 : 0
    const effects = controller && controller.activeEffects
      ? controller.activeEffects : ({})
    _enemySlowRenderMs = Number(effects.enemySlowMs) || 0
    _enemyFreezeRenderMs = Number(effects.enemyFreezeMs) || 0
    _playerSpeedRenderMs = Number(effects.playerSpeedMs) || 0
    _playerSlowRenderMs = Number(effects.playerSlowMs) || 0
    const fieldItem = controller ? controller.fieldItem : null
    _fieldItemRenderKind = fieldItem ? String(fieldItem.kind || "") : ""
    _fieldItemRenderX = fieldItem ? Number(fieldItem.x) || 0 : 0
    _fieldItemRenderY = fieldItem ? Number(fieldItem.y) || 0 : 0
    const minors = controller && controller.minorEnemies
      ? controller.minorEnemies : []
    const shots = controller && controller.projectiles
      ? controller.projectiles : []
    syncMinorRenderModel(minors)
    syncProjectileRenderModel(shots)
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
  }

  onBoardChanged: {
    staticCanvas.requestPaint()
    refreshTrailLayer()
    refreshDynamicModels()
  }

  onPortraitSourceChanged: loadPortrait()
  Component.onCompleted: {
    loadPortrait()
    refreshTrailLayer()
    refreshDynamicModels()
  }

  Connections {
    target: root.controller
    function onFrameChanged() {
      root.refreshTrailLayer()
      root.refreshDynamicModels()
      root._frameRevision++
      if (root.staticLayerDirty(root._cachedBoard, root._cachedClaimRatio,
          root._cachedTopologyRevision, root.board, root.controller.claimRatio,
          root.board ? Number(root.board.topologyRevision) || 0 : -1))
        staticCanvas.requestPaint()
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
    z: dynamicLayer.z + 2
    text: root.effectHudText({
      enemySlowMs: root._enemySlowRenderMs,
      enemyFreezeMs: root._enemyFreezeRenderMs,
      playerSpeedMs: root._playerSpeedRenderMs,
      playerSlowMs: root._playerSlowRenderMs
    })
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
      objectName: "revealedHud"
      width: parent.width * 0.20
      horizontalAlignment: Text.AlignHCenter
      text: "REVEALED " + Math.round(root.controller.claimRatio * 100) + "%"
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
    renderStrategy: Canvas.Threaded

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

  ListModel { id: minorRenderModel }
  ListModel { id: projectileRenderModel }

  Item {
    id: dynamicLayer
    objectName: "dynamicLayer"
    anchors.fill: staticCanvas
    clip: true
    z: staticCanvas.z + 2

    readonly property real cellWidth: root.board
      ? width / Math.max(1, root.board.width) : 0
    readonly property real cellHeight: root.board
      ? height / Math.max(1, root.board.height) : 0
    readonly property real cellSize: Math.min(cellWidth, cellHeight)

    Item {
      id: bossSprite
      objectName: "bossSprite"
      readonly property color hostileColor: root._enemyFreezeRenderMs > 0
        ? Theme.signal : (root._enemySlowRenderMs > 0
          ? Theme.urgent : Theme.primary)
      visible: root._bossRenderVisible
      width: Math.max(16, dynamicLayer.cellSize * 3.5)
      height: width
      x: root._bossRenderVisible
        ? (root._bossRenderX + 0.5)
          * dynamicLayer.cellWidth - width / 2 : 0
      y: root._bossRenderVisible
        ? (root._bossRenderY + 0.5)
          * dynamicLayer.cellHeight - height / 2 : 0

      Rectangle {
        anchors.fill: parent
        anchors.margins: parent.width * 0.13
        color: "transparent"
        border.color: bossSprite.hostileColor
        border.width: Math.max(2, parent.width * 0.10)
        radius: width * 0.18
        rotation: root._frameRevision * 2.6
      }
      Rectangle {
        anchors.centerIn: parent
        width: parent.width * 0.48
        height: width
        color: "transparent"
        border.color: bossSprite.hostileColor
        border.width: Math.max(1, parent.width * 0.07)
        radius: width * 0.18
        rotation: -root._frameRevision * 3.1
      }
    }

    Repeater {
      objectName: "minorRepeater"
      model: minorRenderModel

      delegate: Item {
        id: minorSprite
        objectName: "minorSprite"
        required property int index
        required property string entityKind
        required property real entityX
        required property real entityY
        visible: entityKind.length > 0
        width: Math.max(10, dynamicLayer.cellSize * 1.84)
        height: width
        x: entityKind.length > 0
          ? (entityX + 0.5) * dynamicLayer.cellWidth - width / 2 : 0
        y: entityKind.length > 0
          ? (entityY + 0.5) * dynamicLayer.cellHeight - height / 2 : 0
        rotation: root._frameRevision * -3.4 + index * 37

        Rectangle {
          anchors.fill: parent
          anchors.margins: parent.width * 0.10
          color: Theme.primary
          border.color: Theme.background
          border.width: Math.max(1, parent.width * 0.08)
          radius: minorSprite.index % 2 === 0 ? width * 0.16 : width / 2
        }
      }
    }

    Item {
      id: telegraphLayer
      objectName: "telegraphLayer"
      anchors.fill: parent
      readonly property var presentation: {
        const revision = root._frameRevision
        return root.telegraphPresentation(root.controller.telegraphTarget,
          root.controller.telegraphKind, revision)
      }
      readonly property real markerRadius: Math.max(9,
        dynamicLayer.cellSize * (1.2
          + (presentation ? presentation.pulse : 0) * 0.7))
      readonly property real targetX: presentation
        ? (presentation.x + 0.5) * dynamicLayer.cellWidth : 0
      readonly property real targetY: presentation
        ? (presentation.y + 0.5) * dynamicLayer.cellHeight : 0
      readonly property real estimatedLabelWidth: presentation
        ? presentation.label.length * Math.max(10, markerRadius * 0.72) * 0.65 : 0
      readonly property var pixelLayout: root.telegraphPixelLayout(
        targetX, targetY, markerRadius, estimatedLabelWidth,
        Math.max(10, markerRadius * 0.86), width, height)
      visible: !!presentation

      Shape {
        id: telegraphAimLine
        objectName: "telegraphAimLine"
        anchors.fill: parent
        readonly property real originX: (root._bossRenderX + 0.5)
          * dynamicLayer.cellWidth
        readonly property real originY: (root._bossRenderY + 0.5)
          * dynamicLayer.cellHeight
        readonly property real targetX: telegraphLayer.pixelLayout.centerX
        readonly property real targetY: telegraphLayer.pixelLayout.centerY
        readonly property real lineLength: Math.hypot(
          targetX - originX, targetY - originY)
        visible: root._bossRenderVisible && !!telegraphLayer.presentation
        opacity: telegraphLayer.presentation
          ? 0.42 + telegraphLayer.presentation.pulse * 0.28 : 0

        ShapePath {
          strokeColor: Theme.urgent
          strokeWidth: Math.max(1.5, telegraphLayer.markerRadius * 0.10)
          strokeStyle: ShapePath.DashLine
          dashPattern: [3, 2]
          fillColor: "transparent"
          startX: telegraphAimLine.originX
          startY: telegraphAimLine.originY
          PathLine {
            x: telegraphAimLine.targetX
            y: telegraphAimLine.targetY
          }
        }
      }

      Rectangle {
        x: telegraphLayer.pixelLayout.centerX - telegraphLayer.markerRadius
        y: telegraphLayer.pixelLayout.centerY - telegraphLayer.markerRadius
        width: telegraphLayer.markerRadius * 2
        height: width
        radius: width / 2
        color: "transparent"
        border.color: Theme.urgent
        border.width: Math.max(2, telegraphLayer.markerRadius * 0.12)
        opacity: telegraphLayer.presentation
          ? 0.62 + telegraphLayer.presentation.pulse * 0.30 : 0
      }
      Rectangle {
        x: telegraphLayer.pixelLayout.centerX - telegraphLayer.markerRadius * 1.25
        y: telegraphLayer.pixelLayout.centerY - 1
        width: telegraphLayer.markerRadius * 2.5
        height: 2
        color: Theme.urgent
      }
      Rectangle {
        x: telegraphLayer.pixelLayout.centerX - 1
        y: telegraphLayer.pixelLayout.centerY - telegraphLayer.markerRadius * 1.25
        width: 2
        height: telegraphLayer.markerRadius * 2.5
        color: Theme.urgent
      }
      Text {
        text: telegraphLayer.presentation ? telegraphLayer.presentation.label : ""
        x: telegraphLayer.pixelLayout.labelX - width / 2
        y: telegraphLayer.pixelLayout.labelY
        color: Theme.urgent
        font.family: Theme.fontFamily
        font.pixelSize: Math.max(10, telegraphLayer.markerRadius * 0.72)
        font.bold: true
      }
    }

    Repeater {
      objectName: "projectileRepeater"
      model: projectileRenderModel

      delegate: Item {
        id: projectileSprite
        objectName: "projectileSprite"
        required property int index
        required property string shotKind
        required property real shotX
        required property real shotY
        required property real shotVx
        required property real shotVy
        required property real shotRadius
        readonly property string visual: root.projectileVisual({ kind: shotKind })
        readonly property real baseRadius: Math.max(3, dynamicLayer.cellSize * 0.52)
        readonly property real fieldRadius: Math.max(baseRadius * 2,
          (shotRadius || 2.5) * dynamicLayer.cellSize)
        readonly property real headingDegrees:
          Math.atan2(shotVy, shotVx) * 180 / Math.PI
        visible: shotKind.length > 0
        width: visual === "field" ? fieldRadius * 2 : baseRadius * 3
        height: width
        x: shotKind.length > 0
          ? (shotX + 0.5) * dynamicLayer.cellWidth - width / 2 : 0
        y: shotKind.length > 0
          ? (shotY + 0.5) * dynamicLayer.cellHeight - height / 2 : 0

        Rectangle {
          visible: projectileSprite.visual === "aimed"
            || projectileSprite.visual === "spread"
          anchors.centerIn: parent
          width: projectileSprite.baseRadius * 2.5
          height: Math.max(2, projectileSprite.baseRadius * 0.75)
          radius: height / 2
          color: Theme.urgent
          rotation: projectileSprite.headingDegrees
        }
        Item {
          anchors.fill: parent
          visible: projectileSprite.visual === "cross"

          Rectangle {
            anchors.centerIn: parent
            width: projectileSprite.baseRadius * 0.7
            height: projectileSprite.baseRadius * 2
            color: Theme.urgent
          }
          Rectangle {
            anchors.centerIn: parent
            width: projectileSprite.baseRadius * 2
            height: projectileSprite.baseRadius * 0.7
            color: Theme.urgent
          }
        }
        Item {
          anchors.fill: parent
          visible: projectileSprite.visual === "x"

          Rectangle {
            anchors.centerIn: parent
            width: projectileSprite.baseRadius * 2.4
            height: Math.max(2, projectileSprite.baseRadius * 0.55)
            color: Theme.urgent
            rotation: 45
          }
          Rectangle {
            anchors.centerIn: parent
            width: projectileSprite.baseRadius * 2.4
            height: Math.max(2, projectileSprite.baseRadius * 0.55)
            color: Theme.urgent
            rotation: -45
          }
        }
        Rectangle {
          visible: projectileSprite.visual === "homing"
          anchors.centerIn: parent
          width: projectileSprite.baseRadius * 2.4
          height: width
          radius: width / 2
          color: "transparent"
          border.color: Theme.urgent
          border.width: Math.max(1, projectileSprite.baseRadius * 0.24)
          rotation: root._frameRevision * 4.6
        }
        Rectangle {
          visible: projectileSprite.visual === "field"
          anchors.fill: parent
          radius: width / 2
          color: "transparent"
          border.color: Theme.urgent
          border.width: Math.max(1, projectileSprite.baseRadius * 0.22)
          opacity: 0.72

          Rectangle {
            anchors.fill: parent
            anchors.margins: parent.border.width
            radius: width / 2
            color: Theme.urgent
            opacity: 0.17
          }
        }
      }
    }

    Text {
      id: fieldItemSprite
      objectName: "fieldItemSprite"
      readonly property var labels: ({
        "time": "+10", "enemy-slow": "SLOW",
        "enemy-freeze": "FREEZE", "player-speed": "SPEED"
      })
      readonly property string itemKind: root._fieldItemRenderKind
      readonly property real itemX: root._fieldItemRenderX
      readonly property real itemY: root._fieldItemRenderY
      visible: itemKind.length > 0
      text: itemKind.length > 0 ? labels[itemKind] || "ITEM" : ""
      x: itemKind.length > 0
        ? (itemX + 0.5) * dynamicLayer.cellWidth - width / 2 : 0
      y: itemKind.length > 0
        ? (itemY + 0.5) * dynamicLayer.cellHeight - height / 2 : 0
      color: Theme.signal
      style: Text.Outline
      styleColor: Theme.background
      font.family: Theme.fontFamily
      font.pixelSize: Math.max(9, Math.floor(dynamicLayer.cellSize * 0.82))
      font.bold: true
    }
  }
  Item {
    id: trailLayer
    objectName: "trailLayer"
    anchors.fill: dynamicLayer
    clip: true
    visible: !!root.board
    z: staticCanvas.z + 1
    property var segments: []
    readonly property real cellWidth: root.board
      ? width / Math.max(1, root.board.width) : 0
    readonly property real cellHeight: root.board
      ? height / Math.max(1, root.board.height) : 0
    readonly property real thickness: Math.max(1,
      Math.min(cellWidth, cellHeight))

    Repeater {
      model: trailLayer.segments

      delegate: Item {
        objectName: "trailSegment"
        required property int index
        required property var modelData
        readonly property bool liveEndpoint:
          index === trailLayer.segments.length - 1 && !!root.board
        readonly property real endX: {
          const revision = root._frameRevision
          return liveEndpoint ? root.displayedPlayer(root.board).x : modelData.x2
        }
        readonly property real endY: {
          const revision = root._frameRevision
          return liveEndpoint ? root.displayedPlayer(root.board).y : modelData.y2
        }
        readonly property bool horizontal:
          Math.abs(endY - modelData.y1) <= 0.000001
        x: (horizontal ? Math.min(modelData.x1, endX)
          : modelData.x1) * trailLayer.cellWidth - trailLayer.thickness / 2
        y: (horizontal ? modelData.y1
          : Math.min(modelData.y1, endY)) * trailLayer.cellHeight
          - trailLayer.thickness / 2
        width: horizontal
          ? Math.abs(endX - modelData.x1) * trailLayer.cellWidth
            + trailLayer.thickness
          : trailLayer.thickness
        height: horizontal ? trailLayer.thickness
          : Math.abs(endY - modelData.y1) * trailLayer.cellHeight
            + trailLayer.thickness

        Rectangle {
          anchors.fill: parent
          anchors.margins: -Math.max(2, trailLayer.thickness * 0.55)
          radius: trailLayer.thickness * 0.55
          color: root.board && root.board.mode === "retracting"
            ? Theme.signal : Theme.primary
          opacity: 0.22
        }
        Rectangle {
          anchors.fill: parent
          radius: trailLayer.thickness * 0.15
          color: root.board && root.board.mode === "retracting"
            ? Theme.signal : Theme.primary
        }
      }
    }
  }

  Item {
    id: playerPlayfieldClip
    objectName: "playerPlayfieldClip"
    anchors.fill: dynamicLayer
    clip: true
    visible: !!root.board
    z: dynamicLayer.z + 1

    Rectangle {
      id: playerAvatarFrame
      objectName: "playerAvatarFrame"
      property url avatarSource: Qt.resolvedUrl("../assets/portraits/dhh.png")
      width: root.board ? playerPlayfieldClip.width / Math.max(1, root.board.width) * root.playerVisualCells : 0
      height: width
      radius: width / 2
      clip: true
      border.width: Math.max(1, width * 0.10)
      border.color: {
        return root.board && (root.board.mode === "retracting"
          || root._playerSlowRenderMs > 0)
          ? Theme.urgent : Theme.signal
      }
      x: {
        const revision = root._frameRevision
        if (!root.board) return 0
        const position = root.displayedPlayer(root.board)
        return position.x * playerPlayfieldClip.width / root.board.width - width / 2
      }
      y: {
        const revision = root._frameRevision
        if (!root.board) return 0
        const position = root.displayedPlayer(root.board)
        return position.y * playerPlayfieldClip.height / root.board.height - height / 2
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
      top: dynamicLayer.bottom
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
