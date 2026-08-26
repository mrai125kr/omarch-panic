.pragma library

function edgeKey(x1, y1, x2, y2) {
  if (x1 < x2 || (x1 === x2 && y1 < y2))
    return x1 + "," + y1 + ":" + x2 + "," + y2
  return x2 + "," + y2 + ":" + x1 + "," + y1
}

function makeSegment(x1, y1, x2, y2, claimedX, claimedY,
                     unclaimedX, unclaimedY) {
  return {
    key: edgeKey(x1, y1, x2, y2),
    x1: x1,
    y1: y1,
    x2: x2,
    y2: y2,
    dx: x2 - x1,
    dy: y2 - y1,
    claimedX: claimedX,
    claimedY: claimedY,
    unclaimedX: unclaimedX,
    unclaimedY: unclaimedY,
    successor: -1,
    predecessor: -1,
    startPort: null,
    endPort: null
  }
}

function turnRank(inDx, inDy, outDx, outDy) {
  var cross = inDx * outDy - inDy * outDx
  var dot = inDx * outDx + inDy * outDy
  if (cross < 0) return 0
  if (dot > 0) return 1
  if (cross > 0) return 2
  return 3
}

function pairAtVertices(segments) {
  var incomingByVertex = ({})
  var outgoingByVertex = ({})
  var portsByVertex = ({})

  function append(table, key, segmentIndex) {
    if (!table[key]) table[key] = []
    table[key].push(segmentIndex)
  }

  for (var index = 0; index < segments.length; index++) {
    var segment = segments[index]
    append(outgoingByVertex, segment.x1 + "," + segment.y1, index)
    append(incomingByVertex, segment.x2 + "," + segment.y2, index)
  }

  var vertexKeys = Object.keys(incomingByVertex)
  for (var vertexIndex = 0; vertexIndex < vertexKeys.length; vertexIndex++) {
    var vertexKey = vertexKeys[vertexIndex]
    var incoming = incomingByVertex[vertexKey]
    var available = (outgoingByVertex[vertexKey] || []).slice()
    var ports = []

    for (var incomingOffset = 0; incomingOffset < incoming.length; incomingOffset++) {
      if (available.length === 0) break
      var incomingIndex = incoming[incomingOffset]
      var incomingSegment = segments[incomingIndex]
      var bestOffset = 0
      var bestRank = 5
      var bestIndex = segments.length

      for (var candidateOffset = 0; candidateOffset < available.length;
           candidateOffset++) {
        var outgoingIndex = available[candidateOffset]
        var outgoingSegment = segments[outgoingIndex]
        var rank = turnRank(incomingSegment.dx, incomingSegment.dy,
                            outgoingSegment.dx, outgoingSegment.dy)
        if (rank < bestRank || (rank === bestRank && outgoingIndex < bestIndex)) {
          bestOffset = candidateOffset
          bestRank = rank
          bestIndex = outgoingIndex
        }
      }

      var pairedOutgoing = available.splice(bestOffset, 1)[0]
      var port = vertexKey + "#" + ports.length
      segments[incomingIndex].successor = pairedOutgoing
      segments[incomingIndex].endPort = port
      segments[pairedOutgoing].predecessor = incomingIndex
      segments[pairedOutgoing].startPort = port
      ports.push(port)
    }

    if (ports.length > 0) portsByVertex[vertexKey] = ports
  }

  return portsByVertex
}

function buildCycles(segments) {
  var cycles = []
  var assigned = ({})

  for (var start = 0; start < segments.length; start++) {
    if (assigned[start]) continue
    var cycle = []
    var local = ({})
    var edge = start

    while (edge >= 0 && edge < segments.length && !local[edge]
           && cycle.length <= segments.length) {
      local[edge] = true
      cycle.push(edge)
      edge = segments[edge].successor
    }

    if (edge !== start) continue
    for (var offset = 0; offset < cycle.length; offset++)
      assigned[cycle[offset]] = true
    cycles.push(cycle)
  }

  return cycles
}

function build(width, height, cells, claimedValue, unclaimedValue) {
  var segments = []

  function valueAt(x, y) {
    return cells[y * width + x]
  }

  for (var x = 1; x < width; x++) {
    for (var y = 0; y < height; y++) {
      var left = valueAt(x - 1, y)
      var right = valueAt(x, y)
      if (left === claimedValue && right === unclaimedValue)
        segments.push(makeSegment(x, y, x, y + 1, x - 1, y, x, y))
      else if (left === unclaimedValue && right === claimedValue)
        segments.push(makeSegment(x, y + 1, x, y, x, y, x - 1, y))
    }
  }

  for (var horizontalY = 1; horizontalY < height; horizontalY++) {
    for (var horizontalX = 0; horizontalX < width; horizontalX++) {
      var above = valueAt(horizontalX, horizontalY - 1)
      var below = valueAt(horizontalX, horizontalY)
      if (above === claimedValue && below === unclaimedValue)
        segments.push(makeSegment(horizontalX + 1, horizontalY,
                                  horizontalX, horizontalY,
                                  horizontalX, horizontalY - 1,
                                  horizontalX, horizontalY))
      else if (above === unclaimedValue && below === claimedValue)
        segments.push(makeSegment(horizontalX, horizontalY,
                                  horizontalX + 1, horizontalY,
                                  horizontalX, horizontalY,
                                  horizontalX, horizontalY - 1))
    }
  }

  var segmentByKey = ({})
  for (var index = 0; index < segments.length; index++)
    segmentByKey[segments[index].key] = index

  var portsByVertex = pairAtVertices(segments)
  return {
    segments: segments,
    cycles: buildCycles(segments),
    segmentByKey: segmentByKey,
    portsByVertex: portsByVertex
  }
}

function position(topology, segmentIndex, offset) {
  var segment = topology.segments[segmentIndex]
  var clamped = Math.max(0, Math.min(1, offset))
  return {
    x: segment.x1 + segment.dx * clamped,
    y: segment.y1 + segment.dy * clamped
  }
}

function containsPoint(segment, point) {
  var epsilon = 0.000001
  var cross = (point.x - segment.x1) * segment.dy
            - (point.y - segment.y1) * segment.dx
  if (Math.abs(cross) > epsilon) return false
  var dot = (point.x - segment.x1) * segment.dx
          + (point.y - segment.y1) * segment.dy
  return dot >= -epsilon && dot <= segment.dx * segment.dx
                                  + segment.dy * segment.dy + epsilon
}

function validationFailure(message) {
  return { ok: false, error: message }
}

function isValidSegmentIndex(value, segmentCount) {
  return typeof value === "number" && isFinite(value)
      && Math.floor(value) === value && value >= 0 && value < segmentCount
}

function validate(topology) {
  if (!topology || !topology.segments || !topology.cycles
      || !topology.segmentByKey || !topology.portsByVertex)
    return validationFailure("topology is missing required collections")

  var segments = topology.segments
  var keys = ({})
  for (var index = 0; index < segments.length; index++) {
    var segment = segments[index]
    if (keys[segment.key])
      return validationFailure("duplicate edge key: " + segment.key)
    keys[segment.key] = true
    if (topology.segmentByKey[segment.key] !== index)
      return validationFailure("segmentByKey mismatch for: " + segment.key)
    if (!isValidSegmentIndex(segment.successor, segments.length))
      return validationFailure("invalid successor index for edge: " + segment.key)
    if (!isValidSegmentIndex(segment.predecessor, segments.length))
      return validationFailure("invalid predecessor index for edge: " + segment.key)
    if (segments[segment.successor].predecessor !== index)
      return validationFailure("successor inverse mismatch for edge: " + segment.key)
    if (segments[segment.predecessor].successor !== index)
      return validationFailure("predecessor inverse mismatch for edge: " + segment.key)
  }
  if (Object.keys(topology.segmentByKey).length !== segments.length)
    return validationFailure("segmentByKey contains duplicate or unknown edges")

  for (var start = 0; start < segments.length; start++) {
    var edge = start
    var steps = 0
    do {
      edge = segments[edge].successor
      steps++
      if (steps > segments.length)
        return validationFailure("walk does not close from edge: " + segments[start].key)
    } while (edge !== start)
  }

  var cycleEdges = ({})
  for (var cycleIndex = 0; cycleIndex < topology.cycles.length; cycleIndex++) {
    var cycle = topology.cycles[cycleIndex]
    if (cycle.length === 0) return validationFailure("empty cycle")
    for (var offset = 0; offset < cycle.length; offset++) {
      var cycleEdge = cycle[offset]
      if (cycleEdge < 0 || cycleEdge >= segments.length)
        return validationFailure("cycle contains an unknown edge")
      if (cycleEdges[cycleEdge])
        return validationFailure("edge appears in more than one cycle: "
                                 + segments[cycleEdge].key)
      cycleEdges[cycleEdge] = true
      if (segments[cycleEdge].successor !== cycle[(offset + 1) % cycle.length])
        return validationFailure("cycle successor mismatch for edge: "
                                 + segments[cycleEdge].key)
    }
  }
  if (Object.keys(cycleEdges).length !== segments.length)
    return validationFailure("cycles do not contain every edge")

  return { ok: true }
}
