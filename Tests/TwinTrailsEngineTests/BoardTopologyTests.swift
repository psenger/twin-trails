import Testing
@testable import TwinTrailsEngine

@Suite("Board Topology Tests")
struct BoardTopologyTests {
    let topology = BoardTopology.standard

    @Test func coastalLoopIsClosed24SpaceRingWithExactSpaceCounts() {
        #expect(topology.coastalNodes.count == 24)

        // Verify closed clockwise cycle
        var visited = Set<Int>()
        var current = 0
        for _ in 0..<24 {
            visited.insert(current)
            current = topology.nextClockwiseCoastalID(from: current)
        }
        #expect(visited.count == 24)
        #expect(current == 0)

        var temples = 0
        var gardens = 0
        var seashores = 0
        var hotSprings = 0
        var coastalTowns = Set<Int>()

        for node in topology.coastalNodes {
            switch node.kind {
            case .temple: temples += 1
            case .garden: gardens += 1
            case .seashore: seashores += 1
            case .hotSpring: hotSprings += 1
            case .coastalTown(let idx): coastalTowns.insert(idx)
            }
        }

        #expect(temples == 6)
        #expect(gardens == 5)
        #expect(seashores == 4)
        #expect(hotSprings == 1)
        #expect(coastalTowns == Set(0..<8))
    }

    @Test func mountainTownsAndOrangeTradeNetworkAreValidAndConnected() {
        #expect(topology.mountainTowns.count == 4)
        #expect(topology.mountainTowns.map(\.drawValue) == [2, 3, 4, 3])

        // Every coastal town has degree 2 on orange roads (1 spoke + 1 coastal orange edge)
        for idx in 0..<8 {
            let neighbors = topology.orangeNeighbors(of: .coastalTown(idx))
            #expect(neighbors.count == 2)
        }

        // Half the coastal town pairs have no direct orange edge (e.g., C1-C2 is not an orange road)
        #expect(!topology.orangeNeighbors(of: .coastalTown(1)).contains(.coastalTown(2)))
        #expect(topology.orangeNeighbors(of: .coastalTown(0)).contains(.coastalTown(1)))

        // All 12 merchant nodes form a single connected component
        var visited: Set<MerchantNodeID> = [.mountainTown(0)]
        var queue: [MerchantNodeID] = [.mountainTown(0)]
        while let node = queue.first {
            queue.removeFirst()
            for next in topology.orangeNeighbors(of: node) where !visited.contains(next) {
                visited.insert(next)
                queue.append(next)
            }
        }
        #expect(visited.count == 12)
    }

    @Test func eightRegionsHaveBalancedLandscapesAndStrictEdgeAdjacency() {
        #expect(topology.regions.count == 8)

        var counts: [LandscapeType: Int] = [:]
        for region in topology.regions {
            counts[region.landscape, default: 0] += 1
            // Symmetry check
            for neighbor in region.adjacentRegions {
                #expect(topology.region(neighbor).adjacentRegions.contains(region.id))
            }
        }
        for landscape in LandscapeType.allCases {
            #expect(counts[landscape] == 2)
        }

        // Vertex-only contacts at M1/M2 MUST NOT count as adjacent
        #expect(!topology.region(1).adjacentRegions.contains(6))
        #expect(!topology.region(6).adjacentRegions.contains(1))
        #expect(!topology.region(2).adjacentRegions.contains(5))
        #expect(!topology.region(5).adjacentRegions.contains(2))

        // Shared-edge neighbors MUST be adjacent
        #expect(topology.region(1).adjacentRegions.contains(7))
        #expect(topology.region(2).adjacentRegions.contains(6))
    }

    @Test func nodeToRegionBorderIncidenceIsComplete() {
        // Every coastal town borders exactly 2 regions
        for idx in 0..<8 {
            let borders = topology.borderingRegions(of: .coastalTown(idx))
            #expect(borders.count == 2)
        }
        // Interior mountain towns border 3 or 4 regions
        #expect(Set(topology.mountainTown(0).borderingRegions) == Set([0, 1, 7]))
        #expect(Set(topology.mountainTown(1).borderingRegions) == Set([1, 2, 6, 7]))
        #expect(Set(topology.mountainTown(2).borderingRegions) == Set([2, 3, 5, 6]))
        #expect(Set(topology.mountainTown(3).borderingRegions) == Set([3, 4, 5]))
    }

    @Test func startingPositionsAreDistinctAndSymmetrical() {
        #expect(topology.purpleStart.pilgrimCoastalNodeID == 0)
        #expect(topology.greenStart.pilgrimCoastalNodeID == 12)
        #expect(topology.purpleStart.merchantNodeID == .mountainTown(0))
        #expect(topology.greenStart.merchantNodeID == .mountainTown(3))
        #expect(topology.purpleStart.artistRegionID == 0)
        #expect(topology.greenStart.artistRegionID == 4)
    }
}
