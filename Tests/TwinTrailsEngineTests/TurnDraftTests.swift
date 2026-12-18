import Testing
@testable import TwinTrailsEngine

@Suite("Turn Draft Tests")
struct TurnDraftTests {
    @Test func threeDieDraftCyclesActiveOpponentActiveThenSwapsActivePlayer() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(compassPlayer: .purple, seed: 101))
        #expect(state.phase == .awaitingRoll(activePlayer: .purple))

        // Invalid action before roll is rejected
        #expect(throws: GameRuleError.self) {
            _ = try GameReducer.apply(.selectDie(.pilgrim), to: state)
        }

        // Roll
        state = try GameReducer.apply(.rollDice, to: state)
        #expect(state.phase == .awaitingDieSelection(actingPlayer: .purple, pickIndex: 0))
        for die in state.dice {
            #expect((1...3).contains(die.value))
            #expect(!die.isUsed)
        }

        // Pick 1: Purple picks Pilgrim, moves, skips
        state = try GameReducer.apply(.selectDie(.pilgrim), to: state)
        #expect(throws: GameRuleError.self) {
            _ = try GameReducer.apply(.selectDie(.pilgrim), to: state)
        }
        let move1 = LegalActionGenerator.legalActions(in: state).first!
        state = try GameReducer.apply(move1, to: state)
        if case .awaitingSpaceAction = state.phase {
            state = try GameReducer.apply(.skipSpaceAction, to: state)
        }

        // Pick 2: Opponent (Green) picks Artist, moves, skips
        #expect(state.phase == .awaitingDieSelection(actingPlayer: .green, pickIndex: 1))
        state = try GameReducer.apply(.selectDie(.artist), to: state)
        let move2 = LegalActionGenerator.legalActions(in: state).first!
        state = try GameReducer.apply(move2, to: state)
        if case .awaitingSpaceAction = state.phase {
            state = try GameReducer.apply(.skipSpaceAction, to: state)
        }

        // Pick 3: Active (Purple) uses final Merchant die
        #expect(state.phase == .awaitingDieSelection(actingPlayer: .purple, pickIndex: 2))
        #expect(LegalActionGenerator.legalActions(in: state) == [.selectDie(.merchant)])
        state = try GameReducer.apply(.selectDie(.merchant), to: state)
        let move3 = LegalActionGenerator.legalActions(in: state).first!
        state = try GameReducer.apply(move3, to: state)
        if case .awaitingSpaceAction = state.phase {
            state = try GameReducer.apply(.skipSpaceAction, to: state)
        }

        // Turn 2 starts with Green rolling
        #expect(state.turnNumber == 2)
        #expect(state.activePlayer == .green)
        #expect(state.phase == .awaitingRoll(activePlayer: .green))
    }
}
