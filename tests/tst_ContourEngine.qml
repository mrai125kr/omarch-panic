import QtQuick
import QtTest
import "../src/ContourEngine.js" as ContourEngine

TestCase {
  name: "ContourEngine"

  function expectedSegments(width, height, cells) {
    const expected = ({})
    function add(x1, y1, x2, y2, claimedX, claimedY, unclaimedX, unclaimedY) {
      const key = x1 < x2 || (x1 === x2 && y1 < y2)
                ? x1 + "," + y1 + ":" + x2 + "," + y2
                : x2 + "," + y2 + ":" + x1 + "," + y1
      expected[key] = { x1, y1, x2, y2, dx: x2 - x1, dy: y2 - y1,
                        claimedX, claimedY, unclaimedX, unclaimedY }
    }
    for (let x = 1; x < width; x++) {
      for (let y = 0; y < height; y++) {
        const left = cells[y * width + x - 1]
        const right = cells[y * width + x]
        if (left === 1 && right === 0) add(x, y, x, y + 1, x - 1, y, x, y)
        else if (left === 0 && right === 1) add(x, y + 1, x, y, x, y, x - 1, y)
      }
    }
    for (let y = 1; y < height; y++) {
      for (let x = 0; x < width; x++) {
        const above = cells[(y - 1) * width + x]
        const below = cells[y * width + x]
        if (above === 1 && below === 0) add(x + 1, y, x, y, x, y - 1, x, y)
        else if (above === 0 && below === 1) add(x, y, x + 1, y, x, y, x, y - 1)
      }
    }
    return expected
  }

  function assertUniqueEdges(topology) {
    const seen = ({})
    for (let edge = 0; edge < topology.segments.length; edge++) {
      const key = topology.segments[edge].key
      verify(!seen[key])
      seen[key] = true
      compare(topology.segmentByKey[key], edge)
    }
    compare(Object.keys(seen).length, topology.segments.length)
    compare(Object.keys(topology.segmentByKey).length, topology.segments.length)
  }

  function assertExistingPairedLinksAreInverse(topology) {
    for (let edge = 0; edge < topology.segments.length; edge++) {
      const segment = topology.segments[edge]
      if (segment.successor >= 0)
        compare(topology.segments[segment.successor].predecessor, edge)
      if (segment.predecessor >= 0)
        compare(topology.segments[segment.predecessor].successor, edge)
    }
  }

  function assertClosed(topology) {
    assertUniqueEdges(topology)
    for (let edge = 0; edge < topology.segments.length; edge++) {
      verify(topology.segments[edge].successor >= 0)
      verify(topology.segments[edge].predecessor >= 0)
    }
    assertExistingPairedLinksAreInverse(topology)

    const cycleEdges = ({})
    for (let cycleIndex = 0; cycleIndex < topology.cycles.length; cycleIndex++) {
      const cycle = topology.cycles[cycleIndex]
      verify(cycle.length > 0)
      for (let offset = 0; offset < cycle.length; offset++) {
        const edge = cycle[offset]
        verify(!cycleEdges[edge])
        cycleEdges[edge] = true
        compare(topology.segments[edge].successor,
                cycle[(offset + 1) % cycle.length])
      }
    }
    compare(Object.keys(cycleEdges).length, topology.segments.length)

    for (let start = 0; start < topology.segments.length; start++) {
      let edge = start
      let steps = 0
      do {
        verify(edge >= 0 && edge < topology.segments.length)
        edge = topology.segments[edge].successor
        steps++
        verify(steps <= topology.segments.length)
      } while (edge !== start)
    }
  }

  function test_all_two_by_two_vertex_patterns_have_valid_ports() {
    for (let mask = 0; mask < 16; mask++) {
      const cells = []
      for (let bit = 0; bit < 4; bit++) cells.push((mask >> bit) & 1)
      const topology = ContourEngine.build(2, 2, cells, 1, 0)
      const expected = expectedSegments(2, 2, cells)
      compare(topology.segments.length, Object.keys(expected).length)
      assertUniqueEdges(topology)
      assertExistingPairedLinksAreInverse(topology)

      for (let edge = 0; edge < topology.segments.length; edge++) {
        const segment = topology.segments[edge]
        const wanted = expected[segment.key]
        verify(wanted !== undefined)
        compare(segment.x1, wanted.x1)
        compare(segment.y1, wanted.y1)
        compare(segment.x2, wanted.x2)
        compare(segment.y2, wanted.y2)
        compare(segment.dx, wanted.dx)
        compare(segment.dy, wanted.dy)
        compare(segment.claimedX, wanted.claimedX)
        compare(segment.claimedY, wanted.claimedY)
        compare(segment.unclaimedX, wanted.unclaimedX)
        compare(segment.unclaimedY, wanted.unclaimedY)
      }

      const entering = topology.segments.filter(function(segment) {
        return segment.x2 === 1 && segment.y2 === 1
      })
      const leaving = topology.segments.filter(function(segment) {
        return segment.x1 === 1 && segment.y1 === 1
      })
      compare(entering.length, leaving.length)
      const ports = topology.portsByVertex["1,1"] || []
      compare(ports.length, entering.length)
      const usedPorts = ({})
      for (let incoming = 0; incoming < entering.length; incoming++) {
        verify(entering[incoming].successor >= 0)
        const outgoing = topology.segments[entering[incoming].successor]
        compare(outgoing.x1, 1)
        compare(outgoing.y1, 1)
        compare(entering[incoming].endPort, outgoing.startPort)
        verify(ports.indexOf(entering[incoming].endPort) >= 0)
        verify(!usedPorts[entering[incoming].endPort])
        usedPorts[entering[incoming].endPort] = true

        const actualCross = entering[incoming].dx * outgoing.dy
                          - entering[incoming].dy * outgoing.dx
        const actualDot = entering[incoming].dx * outgoing.dx
                        + entering[incoming].dy * outgoing.dy
        const actualRank = actualCross < 0 ? 0 : actualDot > 0 ? 1
                         : actualCross > 0 ? 2 : 3
        let minimumRank = 4
        for (let candidate = 0; candidate < leaving.length; candidate++) {
          const cross = entering[incoming].dx * leaving[candidate].dy
                      - entering[incoming].dy * leaving[candidate].dx
          const dot = entering[incoming].dx * leaving[candidate].dx
                    + entering[incoming].dy * leaving[candidate].dy
          minimumRank = Math.min(minimumRank,
            cross < 0 ? 0 : dot > 0 ? 1 : cross > 0 ? 2 : 3)
        }
        compare(actualRank, minimumRank)
      }
      for (let outgoing = 0; outgoing < leaving.length; outgoing++) {
        verify(leaving[outgoing].predecessor >= 0)
        compare(topology.segments[leaving[outgoing].predecessor].successor,
                topology.segmentByKey[leaving[outgoing].key])
      }
    }
  }

  function assertInvalidLinkReturnsFailure(propertyName, badValue) {
    const cells = new Array(25).fill(1)
    cells[2 * 5 + 2] = 0
    const topology = ContourEngine.build(5, 5, cells, 1, 0)
    topology.segments[0][propertyName] = badValue
    let result
    let threw = false
    try {
      result = ContourEngine.validate(topology)
    } catch (error) {
      threw = true
    }
    verify(!threw)
    verify(result !== undefined)
    verify(!result.ok)
    verify(result.error.length > 0)
  }

  function test_validate_rejects_malformed_link_indices_without_throwing() {
    const badValues = [undefined, NaN, 0.5, "0"]
    for (let index = 0; index < badValues.length; index++) {
      assertInvalidLinkReturnsFailure("successor", badValues[index])
      assertInvalidLinkReturnsFailure("predecessor", badValues[index])
    }
  }

  function test_all_framed_three_by_three_masks_are_closed() {
    for (let mask = 0; mask < 512; mask++) {
      const cells = new Array(25).fill(1)
      for (let y = 1; y <= 3; y++)
        for (let x = 1; x <= 3; x++)
          cells[y * 5 + x] = (mask >> ((y - 1) * 3 + x - 1)) & 1
      const topology = ContourEngine.build(5, 5, cells, 1, 0)
      verify(ContourEngine.validate(topology).ok)
      assertClosed(topology)
      for (let edge = 0; edge < topology.segments.length; edge++)
        verify(ContourEngine.containsPoint(topology.segments[edge],
          ContourEngine.position(topology, edge, 0.5)))
    }
  }
}
