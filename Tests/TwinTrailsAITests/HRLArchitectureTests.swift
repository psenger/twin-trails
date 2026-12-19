import Foundation
import Testing
import TwinTrailsEngine
@testable import TwinTrailsAI

@Suite("HRL Architecture & Network Tests")
struct HRLArchitectureTests {
    @Test func managerGoalsAreOrderedAndOneHotEncoded() {
        #expect(ManagerGoal.allCases == [.pushFaith, .pushCommerce, .pushCulture, .contestBoard])
        for (idx, goal) in ManagerGoal.allCases.enumerated() {
            #expect(goal.index == idx)
            #expect(ManagerGoal.fromIndex(idx) == goal)
            let oh = goal.oneHot()
            #expect(oh.count == 4)
            #expect(oh[idx] == 1.0)
            #expect(oh.reduce(0, +) == 1.0)
        }
    }

    @Test func actionFeatureEncoderProducesFixedFinitePublicFeatures() throws {
        var (env, result) = try HeadlessEnvironment.start(
            configuration: MatchConfiguration(waveTileMode: .random, seed: 301)
        )
        let obs = result.observation
        let legal = result.legalActions
        #expect(!legal.isEmpty)

        for action in legal {
            let feats = ActionFeatureEncoder.encode(action: action, observation: obs)
            #expect(feats.count == ActionFeatureEncoder.featureDimension)
            #expect(feats.allSatisfy { $0.isFinite })
        }

        // Verify productive vs skip signal
        let skipFeats = ActionFeatureEncoder.encode(action: .skipSpaceAction, observation: obs)
        let giftFeats = ActionFeatureEncoder.encode(action: .artistGift(count: 1), observation: obs)
        #expect(skipFeats[38] == 0.0)
        #expect(giftFeats[38] == 1.0)
        #expect(giftFeats[39] > skipFeats[39])

        // Step once to confirm no runtime issues across phases
        _ = try env.step(actionIndex: 0)
    }

    @Test func intrinsicAndExtrinsicRewardsRespondToGoalProgress() {
        let baseState = GameState.newMatch(configuration: MatchConfiguration(waveTileMode: .random, seed: 404))

        // Faith progress
        var faithState = baseState
        faithState.purple.templeTrack += 1
        let faithIntrinsic = IntrinsicRewardCalculator.intrinsicReward(from: baseState, to: faithState, actor: .purple, goal: .pushFaith)
        let commerceOnFaith = IntrinsicRewardCalculator.intrinsicReward(from: baseState, to: faithState, actor: .purple, goal: .pushCommerce)
        #expect(faithIntrinsic > commerceOnFaith)
        #expect(faithIntrinsic > 1.0)

        // Commerce progress (acquiring wares + earning coins + forging gold slab)
        var commerceState = baseState
        commerceState.purple.wares = [.kimono, .pottery]
        commerceState.purple.coins = 2
        commerceState.purple.goldSlabs = 1
        let commerceIntrinsic = IntrinsicRewardCalculator.intrinsicReward(from: baseState, to: commerceState, actor: .purple, goal: .pushCommerce)
        let faithOnCommerce = IntrinsicRewardCalculator.intrinsicReward(from: baseState, to: commerceState, actor: .purple, goal: .pushFaith)
        #expect(commerceIntrinsic > faithOnCommerce)
        #expect(commerceIntrinsic > 3.0)

        // Culture progress (flipping and gifting paintings)
        var cultureState = baseState
        cultureState.purple.paintingTiles[0].state = .gifted
        cultureState.purple.paintingTiles[1].state = .faceUp
        let cultureIntrinsic = IntrinsicRewardCalculator.intrinsicReward(from: baseState, to: cultureState, actor: .purple, goal: .pushCulture)
        let faithOnCulture = IntrinsicRewardCalculator.intrinsicReward(from: baseState, to: cultureState, actor: .purple, goal: .pushFaith)
        #expect(cultureIntrinsic > faithOnCulture)
        #expect(cultureIntrinsic > 2.0)

        // Board contest progress (stealing wave tile & claiming hot spring)
        var oppOwnedState = baseState
        oppOwnedState.waveTiles[0].owner = .player(.green)
        oppOwnedState.hotSpringOwner = .player(.green)
        var stolenState = oppOwnedState
        stolenState.waveTiles[0].owner = .player(.purple)
        stolenState.hotSpringOwner = .player(.purple)
        let contestIntrinsic = IntrinsicRewardCalculator.intrinsicReward(from: oppOwnedState, to: stolenState, actor: .purple, goal: .contestBoard)
        let faithOnContest = IntrinsicRewardCalculator.intrinsicReward(from: oppOwnedState, to: stolenState, actor: .purple, goal: .pushFaith)
        #expect(contestIntrinsic > faithOnContest)
        #expect(contestIntrinsic > 5.0)

        // Extrinsic turn reward & terminal reward
        let startObs = ObservationEncoder.observe(state: baseState, for: .purple)
        let endObs = ObservationEncoder.observe(state: commerceState, for: .purple)
        #expect(IntrinsicRewardCalculator.extrinsicTurnReward(startObservation: startObs, endObservation: endObs) > 0.0)

        let summary = FinalScoreSummary(
            purple: ScoreBreakdown(faith: 20, commerce: 15, culture: 10, coins: 3),
            green: ScoreBreakdown(faith: 12, commerce: 10, culture: 8, coins: 2),
            winner: .purple,
            decidedByTiebreaker: false
        )
        let winR = IntrinsicRewardCalculator.terminalOutcomeReward(summary: summary, for: .purple)
        let loseR = IntrinsicRewardCalculator.terminalOutcomeReward(summary: summary, for: .green)
        #expect(winR > 1.0)
        #expect(loseR < -1.0)
    }

    @Test func hrlNetworkForwardPassIsDeterministicAndWeightsRoundTripJSON() throws {
        let weights = HRLWeights.xavierInitialized(seed: 12345)
        try weights.validate()

        // JSON serialization round-trip (exact)
        let encoded = try weights.encodeJSONData(quantize: false)
        let decoded = try HRLWeights.decodeJSONData(encoded)
        #expect(decoded == weights)

        // Quantized save & load round-trip
        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-hrl-weights-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmpURL) }
        try weights.save(to: tmpURL, quantize: true)
        let reloaded = try HRLWeights.load(from: tmpURL)
        try reloaded.validate()
        #expect(reloaded.schemaVersion == HRLWeights.currentSchemaVersion)

        // Forward pass determinism
        let netA = try HRLNetwork(weights: weights)
        let netB = try HRLNetwork(weights: decoded)

        let (_, step) = try HeadlessEnvironment.start(
            configuration: MatchConfiguration(waveTileMode: .random, seed: 555)
        )
        let obsFeats = ObservationEncoder.encodeFeatures(step.observation)
        let actionFeats = step.legalActions.map { ActionFeatureEncoder.encode(action: $0, observation: step.observation) }

        let mgrA = netA.forwardManager(observationFeatures: obsFeats)
        let mgrB = netB.forwardManager(observationFeatures: obsFeats)
        #expect(mgrA == mgrB)
        #expect(mgrA.logits.count == 4)
        #expect(abs(mgrA.probabilities.reduce(0, +) - 1.0) < 1e-5)

        let wrkA = netA.forwardWorker(observationFeatures: obsFeats, goal: .pushCommerce, actionFeaturesList: actionFeats)
        let wrkB = netB.forwardWorker(observationFeatures: obsFeats, goal: .pushCommerce, actionFeaturesList: actionFeats)
        #expect(wrkA == wrkB)
        #expect(wrkA.logits.count == step.legalActions.count)
        #expect(abs(wrkA.probabilities.reduce(0, +) - 1.0) < 1e-5)
    }

    @Test func weightsValidationRejectsBadVersionOrShapes() {
        var bad = HRLWeights.xavierInitialized(seed: 1)
        bad.manager.bPolicy = [0.0, 0.0] // wrong length (should be 4)
        #expect(throws: HRLWeightsError.self) {
            try bad.validate()
        }

        let badVersion = HRLWeights(
            schemaVersion: 99,
            architecture: bad.architecture,
            metadata: bad.metadata,
            manager: HRLWeights.xavierInitialized(seed: 1).manager,
            worker: bad.worker
        )
        #expect(throws: HRLWeightsError.unsupportedSchemaVersion(99)) {
            try badVersion.validate()
        }
    }
}
