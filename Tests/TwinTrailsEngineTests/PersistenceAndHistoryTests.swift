import Testing
@testable import TwinTrailsEngine

@Suite("Persistence & History Tests")
struct PersistenceAndHistoryTests {
    @Test func undoRedoRestoresSnapshotsAndClearsRedoOnNewBranch() throws {
        let initial = GameState.newMatch(configuration: MatchConfiguration(seed: 55))
        var history = MatchHistory(initialState: initial)
        #expect(!history.canUndo)
        #expect(!history.canRedo)

        let afterRoll = try history.apply(.rollDice)
        #expect(history.canUndo)
        #expect(!history.canRedo)

        let afterPick = try history.apply(.selectDie(.pilgrim))
        #expect(history.undoStack.count == 2)

        // Undo back to afterRoll
        let undone1 = history.undo()
        #expect(undone1 == afterRoll)
        #expect(history.canRedo)

        // Redo back to afterPick
        let redone = history.redo()
        #expect(redone == afterPick)
        #expect(!history.canRedo)

        // Undo and branch to Artist instead -> redo stack clears
        _ = history.undo()
        _ = try history.apply(.selectDie(.artist))
        #expect(!history.canRedo)
    }

    @Test func matchHistorySerializesAndDeserializesLosslessly() throws {
        var history = MatchHistory(initialState: GameState.newMatch(configuration: MatchConfiguration(
            purpleName: "Sora",
            greenName: "Ren",
            compassPlayer: .green,
            waveTileMode: .random,
            seed: 2026
        )))

        // Play several steps
        for _ in 0..<8 {
            let legal = LegalActionGenerator.legalActions(in: history.current)
            guard let first = legal.first else { break }
            _ = try history.apply(first)
        }
        _ = history.undo()

        let jsonData = try history.encodeJSON()
        let restored = try MatchHistory.decodeJSON(jsonData)

        #expect(restored == history)
        #expect(restored.current.rng == history.current.rng)
        #expect(restored.current.moveLog == history.current.moveLog)
        #expect(restored.undoStack.count == history.undoStack.count)
        #expect(restored.redoStack.count == history.redoStack.count)
    }
}
