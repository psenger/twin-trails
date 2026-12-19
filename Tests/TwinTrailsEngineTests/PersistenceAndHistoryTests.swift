import Foundation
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

    @Test func legacyPhase1MatchConfigurationDecodesWithHumanDefaults() throws {
        let legacyJSON = """
        {
          "purpleName": "Aiko",
          "greenName": "Kenji",
          "compassPlayer": "green",
          "waveTileMode": { "disabled": {} },
          "seed": 4242
        }
        """
        let data = Data(legacyJSON.utf8)
        let config = try JSONDecoder().decode(MatchConfiguration.self, from: data)
        #expect(config.purpleName == "Aiko")
        #expect(config.greenName == "Kenji")
        #expect(config.purpleAvatar == .ronin)
        #expect(config.greenAvatar == .samurai)
        #expect(config.purpleController == .human)
        #expect(config.greenController == .human)
        #expect(config.purpleAIDifficulty == .tabibito)
        #expect(config.greenAIDifficulty == .tabibito)
        #expect(config.compassPlayer == .green)
        #expect(config.waveTileMode == .disabled)
        #expect(config.seed == 4242)
    }

    @Test func legacyHeuristicAIControllerKindDecodesAsAIAndDifficultyOrderMatchesSpec() throws {
        let legacyKindData = Data(#""heuristicAI""#.utf8)
        let decodedKind = try JSONDecoder().decode(PlayerControllerKind.self, from: legacyKindData)
        #expect(decodedKind == .ai)

        let allLevels = AIDifficulty.allCases
        #expect(allLevels == [.grasshopper, .deshi, .tabibito, .takumi, .sensei])
        #expect(allLevels.map(\.displayName) == ["Grasshopper", "Deshi", "Tabibito", "Takumi", "Sensei"])
        #expect(allLevels.map(\.skillLabel) == ["Trivial", "Novice", "Traveler", "Artisan", "Master"])
        #expect(AIDifficulty.grasshopper < AIDifficulty.sensei)

        let aiConfig = MatchConfiguration(
            purpleName: "Sora",
            greenName: "Bot",
            purpleController: .human,
            greenController: .ai,
            purpleAIDifficulty: .deshi,
            greenAIDifficulty: .sensei,
            seed: 9001
        )
        let encoded = try JSONEncoder().encode(aiConfig)
        let roundTripped = try JSONDecoder().decode(MatchConfiguration.self, from: encoded)
        #expect(roundTripped == aiConfig)
        #expect(roundTripped.controller(for: .purple) == .human)
        #expect(roundTripped.controller(for: .green) == .ai)
        #expect(roundTripped.aiDifficulty(for: .green) == .sensei)
    }

    @Test func legacyPhase1MatchHistoryJSONDecodesCleanly() throws {
        var history = MatchHistory(initialState: GameState.newMatch(configuration: MatchConfiguration(seed: 123)))
        _ = try history.apply(.rollDice)
        let encoded = try history.encodeJSON()
        var jsonObject = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])

        func stripControllerFields(from stateDict: inout [String: Any]) {
            if var config = stateDict["configuration"] as? [String: Any] {
                config.removeValue(forKey: "purpleController")
                config.removeValue(forKey: "greenController")
                config.removeValue(forKey: "purpleAIDifficulty")
                config.removeValue(forKey: "greenAIDifficulty")
                stateDict["configuration"] = config
            }
        }

        if var current = jsonObject["current"] as? [String: Any] {
            stripControllerFields(from: &current)
            jsonObject["current"] = current
        }
        if var undo = jsonObject["undoStack"] as? [[String: Any]] {
            for i in undo.indices {
                stripControllerFields(from: &undo[i])
            }
            jsonObject["undoStack"] = undo
        }

        let legacyData = try JSONSerialization.data(withJSONObject: jsonObject)
        let decoded = try MatchHistory.decodeJSON(legacyData)
        #expect(decoded.current.configuration.purpleController == .human)
        #expect(decoded.current.configuration.greenController == .human)
        #expect(decoded.current.configuration.purpleAIDifficulty == .tabibito)
        #expect(decoded.current.configuration.greenAIDifficulty == .tabibito)
    }
}
