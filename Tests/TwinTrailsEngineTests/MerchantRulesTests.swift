import Testing
@testable import TwinTrailsEngine

@Suite("Merchant Rules Tests")
struct MerchantRulesTests {
    @Test func merchantCanShareMountainTownAndPassThroughOccupiedCoastalTown() {
        var state = GameState.newMatch(configuration: MatchConfiguration(seed: 20))
        // Purple Merchant at M0, Green Merchant at M1 -> Purple can end at M1 (shared Mountain Town)
        state.purple.merchantNodeID = .mountainTown(0)
        state.green.merchantNodeID = .mountainTown(1)
        let paths1 = MovementCalculator.merchantPaths(for: .purple, dieValue: 1, in: state)
        #expect(paths1.contains([.mountainTown(0), .mountainTown(1)]))

        // Occupy Coastal Town 0 (S2) with Green Pilgrim
        state.green.pilgrimNodeID = state.topology.coastalNodeID(forCoastalTown: 0)
        // Purple CANNOT end on C0 on roll 1
        let paths1Blocked = MovementCalculator.merchantPaths(for: .purple, dieValue: 1, in: state)
        #expect(!paths1Blocked.contains([.mountainTown(0), .coastalTown(0)]))

        // Purple CAN pass through occupied C0 to unoccupied C1 via coastal orange road C0-C1 on roll 2!
        let paths2 = MovementCalculator.merchantPaths(for: .purple, dieValue: 2, in: state)
        #expect(paths2.contains([.mountainTown(0), .coastalTown(0), .coastalTown(1)]))
    }

    @Test func blockedMerchantWithNoLegalPathStaysInPlace() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(seed: 21))
        // Put Purple Merchant at C0, occupy C1 (Green Merchant) and block all roll-1 destinations?
        // Actually C0 connects to M0 (always legal) and C1. To test zero legal paths:
        // Move distance 1 from M0 only reaches C0, C7, M1 (M1 is always legal because Mountain Towns hold 2 Merchants).
        // So verify that if a custom mini topology has only occupied Coastal neighbors, Merchant stays put!
        let tinyTopology = BoardTopology(
            coastalNodes: [
                CoastalNode(id: 0, kind: .coastalTown(townIndex: 0), name: "C0", position: BoardPoint(x: 0.2, y: 0.5), borderingRegions: [0]),
                CoastalNode(id: 1, kind: .coastalTown(townIndex: 1), name: "C1", position: BoardPoint(x: 0.8, y: 0.5), borderingRegions: [0])
            ],
            mountainTowns: [],
            regions: [LandscapeRegion(id: 0, name: "R0", landscape: .mountain, center: BoardPoint(x: 0.5, y: 0.5), adjacentRegions: [])],
            orangeRoads: [OrangeRoadEdge(from: .coastalTown(0), to: .coastalTown(1))],
            waveSlotPositions: [:],
            compassPosition: BoardPoint(x: 0.1, y: 0.1),
            purpleStart: StartingPositions(pilgrimCoastalNodeID: 0, merchantNodeID: .coastalTown(0), artistRegionID: 0),
            greenStart: StartingPositions(pilgrimCoastalNodeID: 1, merchantNodeID: .coastalTown(1), artistRegionID: 0)
        )
        state = GameState.newMatch(configuration: MatchConfiguration(waveTileMode: .disabled, seed: 21), topology: tinyTopology)
        state.dice = [
            CharacterDie(character: .pilgrim, value: 1, isUsed: false),
            CharacterDie(character: .merchant, value: 1, isUsed: false),
            CharacterDie(character: .artist, value: 1, isUsed: false)
        ]
        state.phase = .awaitingDieSelection(actingPlayer: .purple, pickIndex: 0)
        // C1 is occupied by Green Merchant -> Purple Merchant at C0 has ZERO legal paths of length 1!
        state = try GameReducer.apply(.selectDie(.merchant), to: state)
        #expect(state.purple.merchantNodeID == .coastalTown(0))
        #expect(state.phase == .awaitingDieSelection(actingPlayer: .green, pickIndex: 1))
    }

    @Test func mountainTownDrawKeepAndRobustBonus() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(
            waveTileMode: .manual(pilgrim: .sideA, merchant: .sideB, artist: .sideA),
            seed: 22
        ))
        // Give Purple Robust Merchant (+1 draw, 6 capacity)
        state.waveTiles[1].owner = .player(.purple)
        state.purple.merchantNodeID = .mountainTown(0)
        state.phase = .awaitingDestination(actingPlayer: .purple, die: CharacterDie(character: .merchant, value: 1, isUsed: true), isHotSpringRepeat: false)

        // Move to M1 (value 3 + 1 Robust = 4 drawn)
        state = try GameReducer.apply(.moveMerchant(path: [.mountainTown(0), .mountainTown(1)]), to: state)
        state = try GameReducer.apply(.drawMountainWares, to: state)

        guard case .awaitingSpaceAction(_, .mountainTownKeepWares(_, let drawn, let maxKeep), _, _) = state.phase else {
            Issue.record("Expected mountainTownKeepWares")
            return
        }
        #expect(drawn.count == 4)
        #expect(drawn == drawn.sorted())
        #expect(maxKeep == 6)
        #expect(state.wareBag.count == 22)

        // Pre-seed an out-of-order ware so we also verify keeping merges into sorted order
        state.purple.wares = [.fan]
        // Keep 2 of the 4 drawn wares -> 2 return to bag
        state = try GameReducer.apply(.keepDrawnWares(indices: [0, 2]), to: state)
        #expect(state.purple.wares.count == 3)
        #expect(state.purple.wares == state.purple.wares.sorted())
        #expect(state.wareBag.count == 24)
    }

    @Test func coastalTownSellWithCraftyBonusAndImmediateGoldSlabConversion() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(
            waveTileMode: .manual(pilgrim: .sideA, merchant: .sideA, artist: .sideA),
            seed: 23
        ))
        // Crafty Merchant (+1 coin/ware)
        state.waveTiles[1].owner = .player(.purple)
        state.boutiques[0] = BoutiqueToken(id: 0, ware: .kimono, value: 4)
        state.purple.merchantNodeID = .mountainTown(0)
        state.purple.wares = [.kimono, .kimono, .kimono, .fan]
        state.purple.coins = 7 // 7 + (3 * 5) = 22 coins -> 2 Gold Slabs, 2 coins left!

        state.phase = .awaitingDestination(actingPlayer: .purple, die: CharacterDie(character: .merchant, value: 1, isUsed: true), isHotSpringRepeat: false)
        state = try GameReducer.apply(.moveMerchant(path: [.mountainTown(0), .coastalTown(0)]), to: state)
        state = try GameReducer.apply(.sellWares(quantity: 3), to: state)

        #expect(state.purple.wares == [.fan])
        #expect(state.purple.goldSlabs == 2)
        #expect(state.purple.coins == 2)
        #expect(state.bankGoldSlabsRemaining == 10)
        #expect(state.purple.commercePoints == 10) // 2nd slab slot = 10 pts
    }
}
