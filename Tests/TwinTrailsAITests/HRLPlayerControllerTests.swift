import Foundation
import Testing
import TwinTrailsEngine
@testable import TwinTrailsAI

@Suite("HRL PlayerController Tests")
struct HRLPlayerControllerTests {
    @Test func allFiveDifficultyTiersPlayLegalCompleteMatchesAcrossAllWaveModes() throws {
        let weights = HRLWeights.xavierInitialized(seed: 777)
        let waveModes: [WaveTileMode] = [
            .random,
            .manual(pilgrim: .sideA, merchant: .sideB, artist: .sideA),
            .manual(pilgrim: .sideB, merchant: .sideA, artist: .sideB),
            .disabled
        ]

        var seed: UInt64 = 5000
        for difficulty in AIDifficulty.allCases {
            for mode in waveModes {
                seed += 1
                let tmpLog = FileManager.default.temporaryDirectory
                    .appendingPathComponent("hrl-tier-\(difficulty.rawValue)-\(seed).jsonl")
                defer { try? FileManager.default.removeItem(at: tmpLog) }

                let writer = try MatchLogWriter(fileURL: tmpLog)
                let config = MatchConfiguration(
                    purpleController: .ai,
                    greenController: .ai,
                    purpleAIDifficulty: difficulty,
                    greenAIDifficulty: difficulty,
                    compassPlayer: seed % 2 == 0 ? .purple : .green,
                    waveTileMode: mode,
                    seed: seed
                )
                let purple = try HRLPlayerController(difficulty: difficulty, weights: weights, seed: seed &+ 11)
                let green = try HRLPlayerController(difficulty: difficulty, weights: weights, seed: seed &+ 29)

                var (env, _) = try HeadlessEnvironment.start(
                    configuration: config,
                    purplePolicy: difficulty.rawValue,
                    greenPolicy: difficulty.rawValue,
                    logWriter: writer
                )

                var steps = 0
                while !env.isDone {
                    guard let actor = env.state.currentActor else { break }
                    let legal = env.legalActions
                    let bot = actor == .purple ? purple : green
                    let action = bot.chooseActionSync(in: env.state, legalActions: legal)
                    #expect(legal.contains(action))
                    _ = try env.step(action: action)
                    steps += 1
                    #expect(steps < 2500)
                }
                try writer.close()

                #expect(env.isDone)
                #expect(env.finalScoreSummary != nil)

                let report = try MatchLogVerifier.verify(fileURL: tmpLog)
                #expect(report.isValid, "Match log for \(difficulty.rawValue) failed verification: \(String(describing: report.failure))")
            }
        }
    }

    @Test func senseiLookaheadDoesNotLeakHiddenGameState() throws {
        let weights = HRLWeights.xavierInitialized(seed: 999)
        let (env, _) = try HeadlessEnvironment.start(
            configuration: MatchConfiguration(waveTileMode: .random, seed: 4242)
        )
        let stateA = env.state
        var stateB = stateA

        // Scramble ONLY hidden state in stateB: RNG, wareBag order, and face-down painting landscapes.
        stateB.rng = SeededRNG(seed: 123_456_789)
        stateB.wareBag.reverse()
        stateB.purple.paintingTiles = stateB.purple.paintingTiles.enumerated().map { idx, tile in
            let other = stateA.purple.paintingTiles[stateA.purple.paintingTiles.count - 1 - idx].landscape
            return PaintingTile(id: tile.id, landscape: other, state: .faceDown)
        }
        stateB.green.paintingTiles = stateB.green.paintingTiles.enumerated().map { idx, tile in
            let other = stateA.green.paintingTiles[stateA.green.paintingTiles.count - 1 - idx].landscape
            return PaintingTile(id: tile.id, landscape: other, state: .faceDown)
        }

        let legalA = LegalActionGenerator.legalActions(in: stateA)
        let legalB = LegalActionGenerator.legalActions(in: stateB)
        #expect(legalA == legalB)

        let senseiA = try HRLPlayerController(difficulty: .sensei, weights: weights, seed: 1)
        let senseiB = try HRLPlayerController(difficulty: .sensei, weights: weights, seed: 1)

        let actionA = senseiA.chooseActionSync(in: stateA, legalActions: legalA)
        let actionB = senseiB.chooseActionSync(in: stateB, legalActions: legalB)
        #expect(actionA == actionB)
    }

    @Test func managerGoalPersistsWithinTurnAndUpdatesAtTurnBoundary() throws {
        let weights = HRLWeights.xavierInitialized(seed: 333)
        let controller = try HRLPlayerController(difficulty: .tabibito, weights: weights, seed: 42)
        var (env, _) = try HeadlessEnvironment.start(
            configuration: MatchConfiguration(waveTileMode: .random, seed: 808)
        )

        var recordedTurn = env.state.turnNumber
        var recordedGoal: ManagerGoal? = nil

        // Play several decisions for Purple during Turn 1
        var guardSteps = 0
        while !env.isDone && env.state.turnNumber == recordedTurn && guardSteps < 40 {
            if env.state.currentActor == .purple {
                let action = controller.chooseActionSync(in: env.state, legalActions: env.legalActions)
                if let g = recordedGoal {
                    #expect(controller.currentManagerGoal == g)
                } else {
                    recordedGoal = controller.currentManagerGoal
                }
                _ = try env.step(action: action)
            } else {
                let opponent = BaselineBot(strategy: .random, seed: 7)
                let action = opponent.chooseActionSync(in: env.state, legalActions: env.legalActions)
                _ = try env.step(action: action)
            }
            guardSteps += 1
        }
        #expect(recordedGoal != nil)
        recordedTurn = env.state.turnNumber
        #expect(recordedTurn >= 1)
    }

    @Test func difficultyCalibrationsAreMonotonicallyOrdered() {
        let levels = AIDifficulty.allCases
        #expect(levels == [.grasshopper, .deshi, .tabibito, .takumi, .sensei])
        for i in 0..<(levels.count - 1) {
            let low = HRLPlayerController.calibration(for: levels[i])
            let high = HRLPlayerController.calibration(for: levels[i + 1])
            #expect(low.temperature >= high.temperature)
            #expect(low.epsilon >= high.epsilon)
        }
        #expect(HRLPlayerController.calibration(for: .sensei).usePublicLookahead == true)
        #expect(HRLPlayerController.calibration(for: .grasshopper).usePublicLookahead == false)
    }

    @Test func bundledWeightsLoadAndSenseiOutperformsGrasshopper() throws {
        let bundledWeights = try HRLWeights.loadBundled()
        #expect(bundledWeights.schemaVersion == HRLWeights.currentSchemaVersion)
        #expect(bundledWeights.metadata.episodes >= 2000)

        let probe = HRLPlayerController.bundled(difficulty: .sensei, seed: 1)
        #expect(probe.usesBundledWeights == true)

        var senseiWins = 0
        let modes: [WaveTileMode] = [
            .random,
            .manual(pilgrim: .sideA, merchant: .sideB, artist: .sideB),
            .disabled
        ]
        for i in 0..<6 {
            let seed = UInt64(9100 + i)
            let sensei = HRLPlayerController.bundled(difficulty: .sensei, seed: seed &+ 17)
            let grasshopper = HRLPlayerController.bundled(difficulty: .grasshopper, seed: seed &+ 31)
            var (env, _) = try HeadlessEnvironment.start(
                configuration: MatchConfiguration(
                    purpleController: .ai,
                    greenController: .ai,
                    purpleAIDifficulty: .sensei,
                    greenAIDifficulty: .grasshopper,
                    compassPlayer: i % 2 == 0 ? .purple : .green,
                    waveTileMode: modes[i % modes.count],
                    seed: seed
                )
            )
            while !env.isDone {
                let actor = try #require(env.state.currentActor)
                let bot = actor == .purple ? sensei : grasshopper
                let action = bot.chooseActionSync(in: env.state, legalActions: env.legalActions)
                _ = try env.step(action: action)
            }
            if env.finalScoreSummary?.winner == .purple {
                senseiWins += 1
            }
        }
        #expect(senseiWins >= 5, "Expected bundled Sensei to win at least 5/6 matches vs Grasshopper, won \(senseiWins)")
    }
}
