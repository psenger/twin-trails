import Testing
@testable import TwinTrailsEngine

@Suite("Endgame, Hot Spring & AI Seam Tests")
struct EndgameAndSeamTests {
    @Test func hotSpringCannotBeSpentOnAcquisitionTurnButWorksOnFutureTurn() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(waveTileMode: .disabled, seed: 40))
        // Turn 1: Purple Pilgrim lands on S10 (Hot Spring) and acquires token
        state.purple.pilgrimNodeID = 9
        state.currentPickIndex = 0
        state.phase = .awaitingDestination(actingPlayer: .purple, die: CharacterDie(character: .pilgrim, value: 1, isUsed: true), isHotSpringRepeat: false)
        state = try GameReducer.apply(.movePilgrim(coastalNodeID: 10), to: state)
        state = try GameReducer.apply(.resolvePilgrimSpace, to: state)

        #expect(state.hotSpringOwner == .player(.purple))
        // MUST NOT offer Hot Spring on same turn acquired -> advances directly to Pick 1 (Green)
        #expect(state.phase == .awaitingDieSelection(actingPlayer: .green, pickIndex: 1))

        // Advance to Turn 2 roll -> Purple now starts turn holding Hot Spring
        state.activePlayer = .green
        state.phase = .awaitingRoll(activePlayer: .green)
        state = try GameReducer.apply(.rollDice, to: state)
        #expect(state.hotSpringEligiblePlayerThisTurn == .purple)

        // When Purple resolves a die on Turn 2, Hot Spring decision MUST be offered!
        state.currentPickIndex = 1
        state.purple.pilgrimNodeID = 0
        let die = CharacterDie(character: .pilgrim, value: 1, isUsed: true)
        state.phase = .awaitingDestination(actingPlayer: .purple, die: die, isHotSpringRepeat: false)
        state = try GameReducer.apply(.movePilgrim(coastalNodeID: 1), to: state) // S1 Garden
        state = try GameReducer.apply(.resolvePilgrimSpace, to: state)

        #expect(state.phase == .awaitingHotSpringDecision(actingPlayer: .purple, lastDie: die))
        #expect(state.purple.gardenTrack == 2)

        // Spend Hot Spring -> returns token to board and repeats Pilgrim (1) from S1 -> S2 (Coastal Town 0)
        state = try GameReducer.apply(.spendHotSpring, to: state)
        #expect(state.hotSpringOwner == .board)
        #expect(state.phase == .awaitingDestination(actingPlayer: .purple, die: die, isHotSpringRepeat: true))
        state = try GameReducer.apply(.movePilgrim(coastalNodeID: 2), to: state)
        state = try GameReducer.apply(.resolvePilgrimSpace, to: state)
        #expect(state.purple.coins == state.boutiques[0].value)
        // Turn advances to Pick 2 (Green)
        #expect(state.phase == .awaitingDieSelection(actingPlayer: .green, pickIndex: 2))
    }

    @Test func endgameTriggeredOnPickOneFinishesAllRemainingPicksInCurrentTurn() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(waveTileMode: .disabled, seed: 41))
        state.purple.templeTrack = 8
        state.purple.pilgrimNodeID = 3 // S4 is Temple
        state.activePlayer = .purple
        state.currentPickIndex = 0
        state.dice = [
            CharacterDie(character: .pilgrim, value: 1, isUsed: false),
            CharacterDie(character: .merchant, value: 1, isUsed: false),
            CharacterDie(character: .artist, value: 1, isUsed: false)
        ]
        state.phase = .awaitingDieSelection(actingPlayer: .purple, pickIndex: 0)

        // Pick 0: Purple reaches Temple 9 -> triggers endgame
        state = try GameReducer.apply(.selectDie(.pilgrim), to: state)
        state = try GameReducer.apply(.movePilgrim(coastalNodeID: 4), to: state)
        state = try GameReducer.apply(.resolvePilgrimSpace, to: state)
        #expect(state.endgameTriggered == true)
        #expect(state.phase == .awaitingDieSelection(actingPlayer: .green, pickIndex: 1))

        // Pick 1: Green still gets their pick
        state = try GameReducer.apply(.selectDie(.merchant), to: state)
        let greenMove = LegalActionGenerator.legalActions(in: state).first!
        state = try GameReducer.apply(greenMove, to: state)
        if case .awaitingSpaceAction = state.phase {
            state = try GameReducer.apply(.skipSpaceAction, to: state)
        }
        #expect(state.phase == .awaitingDieSelection(actingPlayer: .purple, pickIndex: 2))

        // Pick 2: Purple still gets final pick -> then gameOver
        state = try GameReducer.apply(.selectDie(.artist), to: state)
        let purpleArtistMove = LegalActionGenerator.legalActions(in: state).first!
        state = try GameReducer.apply(purpleArtistMove, to: state)
        if case .awaitingSpaceAction = state.phase {
            state = try GameReducer.apply(.skipSpaceAction, to: state)
        }

        if case .gameOver(let summary) = state.phase {
            #expect(summary.purple.faith == 9) // 9 * 1
        } else {
            Issue.record("Expected gameOver after final pick of endgame turn")
        }
    }

    @Test func finalScoringFormulaAndTiebreakers() {
        var state = GameState.newMatch(configuration: MatchConfiguration(seed: 42))
        // Purple: Temple 5 x Garden 4 = 20 Faith, 2 Slabs = 10 Commerce, 4 Gifted = 10 Culture => 40 VP, 7 coins
        state.purple.templeTrack = 5
        state.purple.gardenTrack = 4
        state.purple.goldSlabs = 2
        state.purple.coins = 7
        for i in 0..<4 { state.purple.paintingTiles[i].state = .gifted }

        // Green: Temple 6 x Garden 5 = 30 Faith, 2 Slabs = 10 Commerce, 0 Gifted = 0 Culture => 40 VP, 4 coins
        state.green.templeTrack = 6
        state.green.gardenTrack = 5
        state.green.goldSlabs = 2
        state.green.coins = 4

        let tiebroken = GameReducer.computeFinalScore(state: state)
        #expect(tiebroken.purple.total == 40)
        #expect(tiebroken.green.total == 40)
        #expect(tiebroken.winner == .purple)
        #expect(tiebroken.decidedByTiebreaker == true)

        // Equal coins => shared victory
        state.green.coins = 7
        let shared = GameReducer.computeFinalScore(state: state)
        #expect(shared.winner == nil)
        #expect(shared.decidedByTiebreaker == false)
    }

    @Test func headlessFullGameFuzzSimulationReachesGameOverDeterministically() throws {
        func simulate(seed: UInt64) throws -> GameState {
            var state = GameState.newMatch(configuration: MatchConfiguration(waveTileMode: .random, seed: seed))
            var picker = SeededRNG(seed: seed &+ 999)
            var steps = 0
            while case .gameOver = state.phase {
                break
            }
            while true {
                if case .gameOver = state.phase { break }
                let legal = LegalActionGenerator.legalActions(in: state)
                #expect(!legal.isEmpty, "Legal actions must never be empty before game over (phase: \(state.phase))")
                // Prefer non-skip progress actions so simulation finishes swiftly
                let nonSkip = legal.filter { $0 != .skipSpaceAction && $0 != .keepDrawnWares(indices: []) }
                let pool = nonSkip.isEmpty ? legal : nonSkip
                let chosen = pool.randomElement(using: &picker)!
                state = try GameReducer.apply(chosen, to: state)
                steps += 1
                #expect(steps < 4000, "Match should complete within bounded steps")
            }
            return state
        }

        let runA = try simulate(seed: 777)
        let runB = try simulate(seed: 777)
        #expect(runA == runB)
        #expect(!runA.moveLog.isEmpty)
        if case .gameOver(let summary) = runA.phase {
            #expect(summary.purple.total > 0 || summary.green.total > 0)
        } else {
            Issue.record("Simulation did not end in gameOver")
        }
    }
}
