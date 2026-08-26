import QtQuick
import QtTest
import "../src/ContourEngine.js" as ContourEngine

TestCase {
  name: "ContourEngine"

  function expectedExposedEdges(width, height, cells) {
    let count = 0
    for (let x = 1; x < width; x++)
      for (let y = 0; y < height; y++)
        if (cells[y * width + x - 1] !== cells[y * width + x]) count++
    for (let y = 1; y < height; y++)
      for (let x = 0; x < width; x++)
        if (cells[(y - 1) * width + x] !== cells[y * width + x]) count++
    return count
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

  function assertPairedLinksAreInverse(topology) {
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
    assertPairedLinksAreInverse(topology)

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
      compare(topology.segments.length, expectedExposedEdges(2, 2, cells))
      assertUniqueEdges(topology)
      assertPairedLinksAreInverse(topology)
      if (mask === 0x6 || mask === 0x9) {
        const ports = topology.portsByVertex["1,1"]
        compare(ports.length, 2)
        verify(ports[0] !== ports[1])
        const entering = topology.segments.filter(function(segment) {
          return segment.x2 === 1 && segment.y2 === 1
        })
        compare(entering.length, 2)
        for (let incoming = 0; incoming < entering.length; incoming++) {
          const outgoing = topology.segments[entering[incoming].successor]
          const cross = entering[incoming].dx * outgoing.dy
                      - entering[incoming].dy * outgoing.dx
          verify(cross < 0)
          compare(entering[incoming].endPort, outgoing.startPort)
        }
      }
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
