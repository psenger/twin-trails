import Testing
@testable import TwinTrailsEngine

@Suite("Pilgrim Rules Tests")
struct PilgrimRulesTests {
    @Test func pilgrimPassesThroughOccupiedSpaceAndSkipsWhenLandingOnOccupied() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(seed: 10))
        // Place Purple Pilgrim at S0, Green Pilgrim at S2 (C0), Green Merchant at C1 (S5)
        state.purple.pilgrimNodeID = 0
        state.green.pilgrimNodeID = 2

        // Passing through S2 on a roll of 3 lands cleanly on S3 (occupied S2 counts as step 2)
        let passThrough = MovementCalculator.pilgrimMove(for: .purple, dieValue: 3, in: state)
        #expect(passThrough.destination == 3)
        #expect(passThrough.skippedOccupiedSpaces == 0)

        // Landing directly on S2 on a roll of 2 skips ahead to S3!
        let landOccupied = MovementCalculator.pilgrimMove(for: .purple, dieValue: 2, in: state)
        #expect(landOccupied.destination == 3)
        #expect(landOccupied.skippedOccupiedSpaces == 1)

        // Chain skip: occupy S2 (Green Pilgrim) AND S3 (not possible with Merchant, so put Merchant on S2=C0, Green Pilgrim on S3)
        state.green.merchantNodeID = .coastalTown(0) // occupies S2
        state.green.pilgrimNodeID = 3
        let chainSkip = MovementCalculator.pilgrimMove(for: .purple, dieValue: 2, in: state)
        #expect(chainSkip.destination == 4)
        #expect(chainSkip.skippedOccupiedSpaces == 2)
    }

    @Test func tranquilAndHastyPilgrimWaveModifiers() {
        var state = GameState.newMatch(configuration: MatchConfiguration(
            waveTileMode: .manual(pilgrim: .sideA, merchant: .sideA, artist: .sideA),
            seed: 11
        ))
        // Give Purple Tranquil Pilgrim (sideA)
        state.waveTiles[0].owner = .player(.purple)
        #expect(MovementCalculator.effectivePilgrimSteps(for: .purple, dieValue: 1, in: state) == 1)
        #expect(MovementCalculator.effectivePilgrimSteps(for: .purple, dieValue: 2, in: state) == 1)
        #expect(MovementCalculator.effectivePilgrimSteps(for: .purple, dieValue: 3, in: state) == 2)

        // Switch to Hasty Pilgrim (sideB)
        state.waveTiles[0] = WaveTileState(kind: .pilgrim, side: .sideB, owner: .player(.purple))
        #expect(MovementCalculator.effectivePilgrimSteps(for: .purple, dieValue: 1, in: state) == 2)
        #expect(MovementCalculator.effectivePilgrimSteps(for: .purple, dieValue: 2, in: state) == 3)
        #expect(MovementCalculator.effectivePilgrimSteps(for: .purple, dieValue: 3, in: state) == 4)
    }

    @Test func pilgrimResolvesTempleGardenCoastalTownAndSeashore() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(
            waveTileMode: .manual(pilgrim: .sideA, merchant: .sideB, artist: .sideA),
            seed: 12
        ))
        // Force Purple Pilgrim to land on S1 (Garden)
        state.purple.pilgrimNodeID = 0
        state.phase = .awaitingDestination(actingPlayer: .purple, die: CharacterDie(character: .pilgrim, value: 1, isUsed: true), isHotSpringRepeat: false)
        state = try GameReducer.apply(.movePilgrim(coastalNodeID: 1), to: state)
        state = try GameReducer.apply(.resolvePilgrimSpace, to: state)
        #expect(state.purple.gardenTrack == 2)

        // Force Purple Pilgrim to land on S2 (Coastal Town 0) -> gains Boutique coins without touching Wares
        let expectedCoins = state.boutiques[0].value
        state.phase = .awaitingDestination(actingPlayer: .purple, die: CharacterDie(character: .pilgrim, value: 1, isUsed: true), isHotSpringRepeat: false)
        state = try GameReducer.apply(.movePilgrim(coastalNodeID: 2), to: state)
        state = try GameReducer.apply(.resolvePilgrimSpace, to: state)
        #expect(state.purple.coins == expectedCoins)
        #expect(state.purple.wares.isEmpty)

        // Force Purple Pilgrim to land on S3 (Seashore) -> claims Robust Merchant
        state.phase = .awaitingDestination(actingPlayer: .purple, die: CharacterDie(character: .pilgrim, value: 1, isUsed: true), isHotSpringRepeat: false)
        state = try GameReducer.apply(.movePilgrim(coastalNodeID: 3), to: state)
        state = try GameReducer.apply(.claimOrStealWaveTile(.merchant), to: state)
        #expect(state.hasWavePower(.robustMerchant, for: .purple))
    }

    @Test func stealingRobustMerchantWhileVictimHoldsSixWaresForcesVictimDiscard() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(
            waveTileMode: .manual(pilgrim: .sideA, merchant: .sideB, artist: .sideA),
            seed: 13
        ))
        // All 3 Wave tiles claimed: Green holds Robust Merchant + 6 Wares, Purple holds the other two
        state.waveTiles[0].owner = .player(.purple)
        state.waveTiles[1].owner = .player(.green) // Robust Merchant
        state.waveTiles[2].owner = .player(.purple)
        state.green.wares = [.kimono, .pottery, .doll, .fan, .fan, .doll]
        let initialBagCount = state.wareBag.count

        // Purple lands on Seashore S3 and steals Robust Merchant from Green
        state.purple.pilgrimNodeID = 2
        state.phase = .awaitingDestination(actingPlayer: .purple, die: CharacterDie(character: .pilgrim, value: 1, isUsed: true), isHotSpringRepeat: false)
        state = try GameReducer.apply(.movePilgrim(coastalNodeID: 3), to: state)
        state = try GameReducer.apply(.claimOrStealWaveTile(.merchant), to: state)

        // Actor switches to Green (victim!) to choose 1 Ware to discard
        #expect(state.currentActor == .green)
        if case .awaitingSpaceAction(let actor, .robustMerchantOverflowDiscard(let affected, _, _, _), _, _) = state.phase {
            #expect(actor == .green)
            #expect(affected == .green)
        } else {
            Issue.record("Expected robustMerchantOverflowDiscard phase")
        }

        state = try GameReducer.apply(.discardOverflowWare(.kimono), to: state)
        #expect(state.green.wares.count == 5)
        #expect(state.wareBag.count == initialBagCount + 1)
        #expect(state.hasWavePower(.robustMerchant, for: .purple))
        #expect(state.wareCapacity(for: .green) == 5)
    }

    @Test func seashoreIsNoOpWhenWaveTilesAreDisabled() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(waveTileMode: .disabled, seed: 14))
        state.purple.pilgrimNodeID = 2
        state.currentPickIndex = 0
        state.phase = .awaitingDestination(actingPlayer: .purple, die: CharacterDie(character: .pilgrim, value: 1, isUsed: true), isHotSpringRepeat: false)
        state = try GameReducer.apply(.movePilgrim(coastalNodeID: 3), to: state)

        // Skips space action automatically and moves to pick 1
        #expect(state.phase == .awaitingDieSelection(actingPlayer: .green, pickIndex: 1))
    }
}
