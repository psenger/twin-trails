import Foundation
import TwinTrailsEngine
import TwinTrailsAI

struct HRLTrainerConfig {
    var totalEpisodes: Int = 2000
    var seed: UInt64 = 2026
    var stage1Ratio: Double = 0.35
    var batchSize: Int = 8
    var lrWorker: Float = 0.0025
    var lrManager: Float = 0.0015
    var workerGamma: Float = 0.94
    var managerGamma: Float = 0.97
    var gaeLambda: Float = 0.92
    var valueCoef: Float = 0.5
    var workerEntropyCoef: Float = 0.018
    var managerEntropyCoef: Float = 0.025
    var maxGradNorm: Float = 1.0
    var evalGames: Int = 60
    var evalInterval: Int = 250
    var verifyCount: Int = 10
    var outputURL: URL
    var verifyLogsDir: URL?
}

struct EvaluationMetrics {
    let winRateVsRandom: Double
    let winRateVsHeuristic: Double
    let winRateVsGrasshopper: Double
    let averageVP: Double
}

struct WorkerStepSample {
    let obsFeatures: [Float]
    let goal: ManagerGoal
    let actionFeaturesList: [[Float]]
    let chosenIndex: Int
    let valueEstimate: Float
    var reward: Float
}

struct ManagerTurnSample {
    let obsFeatures: [Float]
    let chosenGoalIndex: Int
    let valueEstimate: Float
    let startObservation: PlayerObservation
    var reward: Float
}

/// Pure-Swift two-stage HRL self-play trainer (Stage 1 Worker intrinsic pre-training ->
/// Stage 2 alternating Manager/Worker A2C self-play across all Wave tile modes).
final class HRLSelfPlayTrainer {
    private let config: HRLTrainerConfig
    private var network: HRLNetwork
    private var bestWeights: HRLWeights
    private var bestEvalScore: Double = -Double.infinity
    private var optimizer: HRLAdamOptimizer
    private var grads: HRLGradients
    private var rng: SeededRNG
    private var checkpointPool: [HRLWeights] = []

    /// Covers `.random`, `.disabled`, and all 6 `WaveTilePower` sides via `.manual`.
    private static let waveCurriculum: [WaveTileMode] = [
        .random,
        .random,
        .disabled,
        .manual(pilgrim: .sideA, merchant: .sideA, artist: .sideA),
        .manual(pilgrim: .sideB, merchant: .sideB, artist: .sideB),
        .manual(pilgrim: .sideA, merchant: .sideB, artist: .sideA),
        .manual(pilgrim: .sideB, merchant: .sideA, artist: .sideB),
        .random,
        .disabled,
        .random
    ]

    init(config: HRLTrainerConfig) {
        self.config = config
        let initial = HRLWeights.xavierInitialized(seed: config.seed)
        self.network = HRLNetwork(validatedWeights: initial)
        self.bestWeights = initial
        self.optimizer = HRLAdamOptimizer(architecture: initial.architecture)
        self.grads = HRLGradients(architecture: initial.architecture)
        self.rng = SeededRNG(seed: config.seed ^ 0xA5A5_5A5A_1234_5678)
        self.checkpointPool = [initial]
    }

    func run() throws -> (weights: HRLWeights, metrics: EvaluationMetrics, verifiedLogs: Int) {
        let startTime = Date()
        let stage1Episodes = max(2, min(config.totalEpisodes, Int(Double(config.totalEpisodes) * config.stage1Ratio)))
        let blockSize = max(4, min(80, max(config.totalEpisodes / 12, 8)))
        let evalInterval = config.evalInterval > 0 ? config.evalInterval : max(50, config.totalEpisodes / 8)
        let checkpointInterval = max(16, min(150, config.totalEpisodes / 10))

        print("TwinTrailsTrainer: starting \(config.totalEpisodes) episodes (Stage 1 Worker pre-training: \(stage1Episodes) eps, Stage 2 Alternating HRL Self-Play: \(config.totalEpisodes - stage1Episodes) eps)")

        var pendingWorkerEpisodes: [[WorkerStepSample]] = []
        var pendingManagerEpisodes: [[ManagerTurnSample]] = []
        var recentVP: [Double] = []
        var recentWins = 0
        var recentCount = 0

        for ep in 1...config.totalEpisodes {
            let inStage1 = ep <= stage1Episodes
            let stage2Ep = ep - stage1Episodes
            // Alternate Manager-only and Worker-fine-tune blocks in Stage 2
            let trainManagerThisEp: Bool
            let trainWorkerThisEp: Bool
            if inStage1 {
                trainManagerThisEp = false
                trainWorkerThisEp = true
            } else {
                let blockIdx = (stage2Ep - 1) / blockSize
                if blockIdx % 2 == 0 {
                    trainManagerThisEp = true
                    trainWorkerThisEp = false
                } else {
                    trainManagerThisEp = false
                    trainWorkerThisEp = true
                }
            }

            let waveMode = Self.waveCurriculum[(ep - 1) % Self.waveCurriculum.count]
            let learnerColor: PlayerColor = (ep % 2 == 0) ? .purple : .green
            let compassColor: PlayerColor = ((ep / 2) % 2 == 0) ? .purple : .green
            let matchSeed = config.seed &* 1_000_003 &+ UInt64(ep)

            let opponent = selectOpponent(inStage1: inStage1, episode: ep, seed: matchSeed &+ 7919)

            let episodeData = try runTrainingEpisode(
                matchSeed: matchSeed,
                waveMode: waveMode,
                compass: compassColor,
                learnerColor: learnerColor,
                opponent: opponent,
                inStage1: inStage1,
                collectWorker: trainWorkerThisEp,
                collectManager: trainManagerThisEp
            )

            recentVP.append(Double(episodeData.learnerVP))
            if episodeData.learnerWon { recentWins += 1 }
            recentCount += 1

            if trainWorkerThisEp && !episodeData.workerSamples.isEmpty {
                pendingWorkerEpisodes.append(episodeData.workerSamples)
            }
            if trainManagerThisEp && !episodeData.managerSamples.isEmpty {
                pendingManagerEpisodes.append(episodeData.managerSamples)
            }

            let isLastEp = (ep == config.totalEpisodes)
            let isStageBoundary = (ep == stage1Episodes)
            let isBlockBoundary = (!inStage1 && stage2Ep % blockSize == 0)

            if pendingWorkerEpisodes.count >= config.batchSize || (isStageBoundary && !pendingWorkerEpisodes.isEmpty) || (isBlockBoundary && !pendingWorkerEpisodes.isEmpty) || (isLastEp && !pendingWorkerEpisodes.isEmpty) {
                let progress = Float(ep) / Float(max(config.totalEpisodes, 1))
                let lr = inStage1 ? config.lrWorker : (config.lrWorker * 0.45 * max(0.25, 1.0 - 0.5 * progress))
                let ent = config.workerEntropyCoef * max(0.25, 1.0 - 0.7 * progress)
                updateWorker(episodes: pendingWorkerEpisodes, lr: lr, entropyCoef: ent)
                pendingWorkerEpisodes.removeAll(keepingCapacity: true)
            }

            if pendingManagerEpisodes.count >= config.batchSize || (isBlockBoundary && !pendingManagerEpisodes.isEmpty) || (isLastEp && !pendingManagerEpisodes.isEmpty) {
                let progress = Float(ep) / Float(max(config.totalEpisodes, 1))
                let lr = config.lrManager * max(0.3, 1.0 - 0.5 * progress)
                let ent = config.managerEntropyCoef * max(0.3, 1.0 - 0.65 * progress)
                updateManager(episodes: pendingManagerEpisodes, lr: lr, entropyCoef: ent)
                pendingManagerEpisodes.removeAll(keepingCapacity: true)
            }

            if ep % checkpointInterval == 0 {
                checkpointPool.append(network.weights)
                if checkpointPool.count > 6 {
                    checkpointPool.removeFirst()
                }
            }

            if ep % evalInterval == 0 || ep == stage1Episodes || isLastEp {
                let quickGames = isLastEp ? config.evalGames : min(24, max(12, config.evalGames / 2))
                let eval = try evaluate(weights: network.weights, gamesPerOpponent: quickGames, baseSeed: 900_000 &+ UInt64(ep))
                let compositeScore = eval.winRateVsHeuristic * 1.4 + eval.winRateVsRandom * 0.6 + eval.averageVP / 120.0
                if compositeScore >= bestEvalScore || isLastEp && bestEvalScore == -Double.infinity {
                    bestEvalScore = compositeScore
                    bestWeights = network.weights
                }
                let stageLabel = inStage1 ? "Stage1-Worker" : (trainManagerThisEp ? "Stage2-Manager" : "Stage2-Worker")
                let trainAvgVP = recentVP.isEmpty ? 0.0 : recentVP.reduce(0, +) / Double(recentVP.count)
                let trainWinPct = recentCount > 0 ? (Double(recentWins) / Double(recentCount)) * 100.0 : 0.0
                let elapsed = Date().timeIntervalSince(startTime)
                print(String(
                    format: "[Ep %4d/%d | %-14s | %5.1fs] trainWin=%.1f%% trainVP=%.1f | eval vsRand=%.1f%% vsHeur=%.1f%% vsGrass=%.1f%% avgVP=%.1f%@",
                    ep,
                    config.totalEpisodes,
                    (stageLabel as NSString).utf8String ?? "",
                    elapsed,
                    trainWinPct,
                    trainAvgVP,
                    eval.winRateVsRandom * 100.0,
                    eval.winRateVsHeuristic * 100.0,
                    eval.winRateVsGrasshopper * 100.0,
                    eval.averageVP,
                    (compositeScore >= bestEvalScore) ? " *" : ""
                ))
                recentVP.removeAll(keepingCapacity: true)
                recentWins = 0
                recentCount = 0
            }
        }

        // Final full evaluation on the best checkpoint
        let finalMetrics = try evaluate(
            weights: bestWeights,
            gamesPerOpponent: max(12, config.evalGames),
            baseSeed: 7_770_000
        )

        let isoFormatter = ISO8601DateFormatter()
        bestWeights.metadata = HRLTrainingMetadata(
            episodes: config.totalEpisodes,
            seed: config.seed,
            trainedAtISO8601: isoFormatter.string(from: Date()),
            winRateVsRandom: finalMetrics.winRateVsRandom,
            winRateVsHeuristic: finalMetrics.winRateVsHeuristic,
            averageVP: finalMetrics.averageVP,
            notes: "Two-stage pure-Swift HRL Manager-Worker A2C self-play across random, manual (all 6 powers), and disabled Wave modes."
        )

        try bestWeights.save(to: config.outputURL, quantize: true)

        // Optional JSONL verification logs
        var verifiedCount = 0
        if let verifyDir = config.verifyLogsDir {
            verifiedCount = try generateAndVerifySampleLogs(
                weights: bestWeights,
                directory: verifyDir,
                count: max(1, config.verifyCount)
            )
        }

        return (bestWeights, finalMetrics, verifiedCount)
    }

    // MARK: - Episode Rollout

    private struct EpisodeRolloutResult {
        let workerSamples: [WorkerStepSample]
        let managerSamples: [ManagerTurnSample]
        let learnerVP: Int
        let learnerWon: Bool
    }

    private func selectOpponent(inStage1: Bool, episode: Int, seed: UInt64) -> any PlayerController {
        let r = nextUnitFloat()
        if inStage1 {
            if r < 0.55 {
                return BaselineBot(strategy: .heuristic, seed: seed)
            } else {
                return BaselineBot(strategy: .random, seed: seed)
            }
        } else {
            if r < 0.25 {
                return BaselineBot(strategy: .heuristic, seed: seed)
            } else if r < 0.35 {
                return BaselineBot(strategy: .random, seed: seed)
            } else if !checkpointPool.isEmpty {
                let idx = Int(rng.next() % UInt64(checkpointPool.count))
                let snap = checkpointPool[idx]
                let diff: AIDifficulty = (episode % 3 == 0) ? .takumi : .tabibito
                return HRLPlayerController(
                    difficulty: diff,
                    network: HRLNetwork(validatedWeights: snap),
                    seed: seed
                )
            } else {
                return BaselineBot(strategy: .heuristic, seed: seed)
            }
        }
    }

    private func runTrainingEpisode(
        matchSeed: UInt64,
        waveMode: WaveTileMode,
        compass: PlayerColor,
        learnerColor: PlayerColor,
        opponent: any PlayerController,
        inStage1: Bool,
        collectWorker: Bool,
        collectManager: Bool
    ) throws -> EpisodeRolloutResult {
        let matchConfig = MatchConfiguration(
            purpleController: .ai,
            greenController: .ai,
            compassPlayer: compass,
            waveTileMode: waveMode,
            seed: matchSeed
        )
        var (env, _) = try HeadlessEnvironment.start(
            configuration: matchConfig,
            purplePolicy: learnerColor == .purple ? "hrl_learner" : "opponent",
            greenPolicy: learnerColor == .green ? "hrl_learner" : "opponent"
        )

        var workerSamples: [WorkerStepSample] = []
        var managerSamples: [ManagerTurnSample] = []

        var currentTurn: Int? = nil
        var activeGoal: ManagerGoal = .contestBoard
        var stepGuard = 0

        while !env.isDone && stepGuard < 600 {
            guard let actor = env.state.currentActor else { break }
            let legal = env.legalActions
            guard !legal.isEmpty else { break }

            if actor != learnerColor {
                let oppAction: GameAction
                if let bot = opponent as? BaselineBot {
                    oppAction = bot.chooseActionSync(in: env.state, legalActions: legal)
                } else if let hrl = opponent as? HRLPlayerController {
                    oppAction = hrl.chooseActionSync(in: env.state, legalActions: legal)
                } else {
                    oppAction = legal[0]
                }
                _ = try env.step(action: oppAction)
                stepGuard += 1
                continue
            }

            let obsBefore = env.currentObservation(for: learnerColor)
            let obsFeatures = ObservationEncoder.encodeFeatures(obsBefore, topology: env.state.topology)

            // Manager turn-boundary goal selection
            if currentTurn != env.state.turnNumber {
                // Close previous turn's Manager reward if any
                if !managerSamples.isEmpty {
                    let lastIdx = managerSamples.count - 1
                    managerSamples[lastIdx].reward = IntrinsicRewardCalculator.extrinsicTurnReward(
                        startObservation: managerSamples[lastIdx].startObservation,
                        endObservation: obsBefore
                    )
                }

                currentTurn = env.state.turnNumber
                if inStage1 {
                    // Balanced uniform goal sampling in Stage 1 so all 4 Worker skills train equally.
                    let gIdx = Int(rng.next() % UInt64(ManagerGoal.allCases.count))
                    activeGoal = ManagerGoal.fromIndex(gIdx)
                } else {
                    let mgrOut = network.forwardManager(observationFeatures: obsFeatures)
                    let gIdx: Int
                    if collectManager {
                        gIdx = HRLNetwork.sampleCategorical(mgrOut.probabilities, using: &rng)
                        managerSamples.append(ManagerTurnSample(
                            obsFeatures: obsFeatures,
                            chosenGoalIndex: gIdx,
                            valueEstimate: mgrOut.value,
                            startObservation: obsBefore,
                            reward: 0.0
                        ))
                    } else {
                        // Slightly stochastic goal selection during Worker fine-tuning
                        let probs = HRLNetwork.softmax(mgrOut.logits, temperature: 0.6)
                        gIdx = HRLNetwork.sampleCategorical(probs, using: &rng)
                    }
                    activeGoal = ManagerGoal.fromIndex(gIdx)
                }
            }

            let chosenIdx: Int
            let action: GameAction
            if legal.count == 1 {
                chosenIdx = 0
                action = legal[0]
                _ = try env.step(action: action)
            } else {
                let actionFeats = legal.map {
                    ActionFeatureEncoder.encode(action: $0, observation: obsBefore, topology: env.state.topology)
                }
                let workerOut = network.forwardWorker(
                    observationFeatures: obsFeatures,
                    goal: activeGoal,
                    actionFeaturesList: actionFeats,
                    computeValue: collectWorker
                )
                if collectWorker {
                    chosenIdx = HRLNetwork.sampleCategorical(workerOut.probabilities, using: &rng)
                } else {
                    let probs = HRLNetwork.softmax(workerOut.logits, temperature: 0.35)
                    chosenIdx = HRLNetwork.sampleCategorical(probs, using: &rng)
                }
                action = legal[chosenIdx]
                _ = try env.step(action: action)

                if collectWorker {
                    let obsAfter = env.currentObservation(for: learnerColor)
                    var stepReward = IntrinsicRewardCalculator.intrinsicReward(
                        from: obsBefore,
                        to: obsAfter,
                        goal: activeGoal
                    )
                    if !inStage1 {
                        // Blend extrinsic VP margin delta during Stage 2 fine-tuning
                        let ext = IntrinsicRewardCalculator.extrinsicTurnReward(startObservation: obsBefore, endObservation: obsAfter)
                        stepReward = 0.65 * stepReward + 1.5 * ext
                    }
                    // Gentle anti-stall shaping when choosing skip despite other legal options
                    if action == .skipSpaceAction && legal.count > 1 {
                        stepReward -= inStage1 ? 0.12 : 0.03
                    }
                    workerSamples.append(WorkerStepSample(
                        obsFeatures: obsFeatures,
                        goal: activeGoal,
                        actionFeaturesList: actionFeats,
                        chosenIndex: chosenIdx,
                        valueEstimate: workerOut.value,
                        reward: stepReward
                    ))
                }
            }

            stepGuard += 1
        }

        // Apply terminal outcome rewards
        let finalObs = env.currentObservation(for: learnerColor)
        let learnerVP = finalObs.selfState.score.total
        var learnerWon = false

        if let summary = env.finalScoreSummary {
            learnerWon = (summary.winner == learnerColor)
            let termReward = IntrinsicRewardCalculator.terminalOutcomeReward(summary: summary, for: learnerColor)
            if !managerSamples.isEmpty {
                let lastIdx = managerSamples.count - 1
                let turnExt = IntrinsicRewardCalculator.extrinsicTurnReward(
                    startObservation: managerSamples[lastIdx].startObservation,
                    endObservation: finalObs
                )
                managerSamples[lastIdx].reward = turnExt + termReward * 1.5
            }
            if !workerSamples.isEmpty {
                let lastIdx = workerSamples.count - 1
                workerSamples[lastIdx].reward += termReward * (inStage1 ? 0.45 : 1.0)
            }
        }

        return EpisodeRolloutResult(
            workerSamples: workerSamples,
            managerSamples: managerSamples,
            learnerVP: learnerVP,
            learnerWon: learnerWon
        )
    }

    // MARK: - A2C Batch Updates

    private func updateWorker(episodes: [[WorkerStepSample]], lr: Float, entropyCoef: Float) {
        var allSamples: [WorkerStepSample] = []
        var allReturns: [Float] = []
        var allAdvantages: [Float] = []

        for ep in episodes where !ep.isEmpty {
            let n = ep.count
            var returns = [Float](repeating: 0, count: n)
            var advs = [Float](repeating: 0, count: n)
            var runningReturn: Float = 0
            var gae: Float = 0

            for t in stride(from: n - 1, through: 0, by: -1) {
                let nextValue: Float = (t + 1 < n) ? ep[t + 1].valueEstimate : 0.0
                let delta = ep[t].reward + config.workerGamma * nextValue - ep[t].valueEstimate
                gae = delta + config.workerGamma * config.gaeLambda * gae
                runningReturn = ep[t].reward + config.workerGamma * runningReturn
                advs[t] = gae
                returns[t] = runningReturn
            }

            allSamples.append(contentsOf: ep)
            allReturns.append(contentsOf: returns)
            allAdvantages.append(contentsOf: advs)
        }

        guard !allSamples.isEmpty else { return }
        normalize(&allAdvantages)

        grads.zeroWorker()
        let scale = 1.0 / Float(allSamples.count)
        for i in 0..<allSamples.count {
            let s = allSamples[i]
            grads.accumulateWorker(
                network: network,
                obsFeatures: s.obsFeatures,
                goal: s.goal,
                actionFeaturesList: s.actionFeaturesList,
                chosenActionIndex: s.chosenIndex,
                advantage: allAdvantages[i],
                targetReturn: allReturns[i],
                valueCoef: config.valueCoef,
                entropyCoef: entropyCoef,
                scale: scale
            )
        }
        grads.clipWorker(maxNorm: config.maxGradNorm)
        optimizer.stepWorker(weights: &network.weights, grads: grads, lr: lr)
    }

    private func updateManager(episodes: [[ManagerTurnSample]], lr: Float, entropyCoef: Float) {
        var allSamples: [ManagerTurnSample] = []
        var allReturns: [Float] = []
        var allAdvantages: [Float] = []

        for ep in episodes where !ep.isEmpty {
            let n = ep.count
            var returns = [Float](repeating: 0, count: n)
            var advs = [Float](repeating: 0, count: n)
            var runningReturn: Float = 0
            var gae: Float = 0

            for t in stride(from: n - 1, through: 0, by: -1) {
                let nextValue: Float = (t + 1 < n) ? ep[t + 1].valueEstimate : 0.0
                let delta = ep[t].reward + config.managerGamma * nextValue - ep[t].valueEstimate
                gae = delta + config.managerGamma * config.gaeLambda * gae
                runningReturn = ep[t].reward + config.managerGamma * runningReturn
                advs[t] = gae
                returns[t] = runningReturn
            }

            allSamples.append(contentsOf: ep)
            allReturns.append(contentsOf: returns)
            allAdvantages.append(contentsOf: advs)
        }

        guard !allSamples.isEmpty else { return }
        normalize(&allAdvantages)

        grads.zeroManager()
        let scale = 1.0 / Float(allSamples.count)
        for i in 0..<allSamples.count {
            let s = allSamples[i]
            grads.accumulateManager(
                network: network,
                obsFeatures: s.obsFeatures,
                chosenGoalIndex: s.chosenGoalIndex,
                advantage: allAdvantages[i],
                targetReturn: allReturns[i],
                valueCoef: config.valueCoef,
                entropyCoef: entropyCoef,
                scale: scale
            )
        }
        grads.clipManager(maxNorm: config.maxGradNorm)
        optimizer.stepManager(weights: &network.weights, grads: grads, lr: lr)
    }

    private func normalize(_ values: inout [Float]) {
        guard values.count > 1 else { return }
        let n = Float(values.count)
        var mean: Float = 0
        for v in values { mean += v }
        mean /= n
        var variance: Float = 0
        for v in values {
            let d = v - mean
            variance += d * d
        }
        let std = sqrt(variance / n) + 1e-6
        for i in values.indices {
            values[i] = (values[i] - mean) / std
        }
    }

    // MARK: - Evaluation & Verification

    func evaluate(weights: HRLWeights, gamesPerOpponent: Int, baseSeed: UInt64) throws -> EvaluationMetrics {
        let net = HRLNetwork(validatedWeights: weights)

        func runSeries(opponentKind: String, seedOffset: UInt64) throws -> (winRate: Double, avgVP: Double) {
            var wins = 0.0
            var totalVP = 0.0
            for i in 0..<gamesPerOpponent {
                let seed = baseSeed &+ seedOffset &+ UInt64(i)
                let waveMode = Self.waveCurriculum[i % Self.waveCurriculum.count]
                let hrlColor: PlayerColor = (i % 2 == 0) ? .purple : .green
                let compass: PlayerColor = ((i / 2) % 2 == 0) ? .purple : .green

                let hrlBot = HRLPlayerController(difficulty: .sensei, network: net, seed: seed &+ 13)
                let oppBot: any PlayerController
                switch opponentKind {
                case "random":
                    oppBot = BaselineBot(strategy: .random, seed: seed &+ 29)
                case "heuristic":
                    oppBot = BaselineBot(strategy: .heuristic, seed: seed &+ 29)
                default:
                    oppBot = HRLPlayerController(difficulty: .grasshopper, network: net, seed: seed &+ 29)
                }

                var (env, _) = try HeadlessEnvironment.start(
                    configuration: MatchConfiguration(
                        purpleController: .ai,
                        greenController: .ai,
                        compassPlayer: compass,
                        waveTileMode: waveMode,
                        seed: seed
                    )
                )

                var guardCounter = 0
                while !env.isDone && guardCounter < 800 {
                    guard let actor = env.state.currentActor else { break }
                    let legal = env.legalActions
                    let action: GameAction
                    if actor == hrlColor {
                        action = hrlBot.chooseActionSync(in: env.state, legalActions: legal)
                    } else if let b = oppBot as? BaselineBot {
                        action = b.chooseActionSync(in: env.state, legalActions: legal)
                    } else if let h = oppBot as? HRLPlayerController {
                        action = h.chooseActionSync(in: env.state, legalActions: legal)
                    } else {
                        action = legal[0]
                    }
                    _ = try env.step(action: action)
                    guardCounter += 1
                }

                if let summary = env.finalScoreSummary {
                    let vp = hrlColor == .purple ? summary.purple.total : summary.green.total
                    totalVP += Double(vp)
                    if summary.winner == hrlColor {
                        wins += 1.0
                    } else if summary.winner == nil {
                        wins += 0.5
                    }
                }
            }
            let d = Double(max(gamesPerOpponent, 1))
            return (wins / d, totalVP / d)
        }

        let vsRand = try runSeries(opponentKind: "random", seedOffset: 0)
        let vsHeur = try runSeries(opponentKind: "heuristic", seedOffset: 10_000)
        let vsGrass = try runSeries(opponentKind: "grasshopper", seedOffset: 20_000)

        return EvaluationMetrics(
            winRateVsRandom: vsRand.winRate,
            winRateVsHeuristic: vsHeur.winRate,
            winRateVsGrasshopper: vsGrass.winRate,
            averageVP: (vsRand.avgVP + vsHeur.avgVP + vsGrass.avgVP) / 3.0
        )
    }

    private func generateAndVerifySampleLogs(weights: HRLWeights, directory: URL, count: Int) throws -> Int {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let net = HRLNetwork(validatedWeights: weights)
        let tiers: [AIDifficulty] = [.grasshopper, .deshi, .tabibito, .takumi, .sensei]
        var verified = 0

        for i in 0..<count {
            let seed = config.seed &+ 500_000 &+ UInt64(i)
            let waveMode = Self.waveCurriculum[i % Self.waveCurriculum.count]
            let pTier = AIDifficulty.sensei
            let gTier = tiers[i % tiers.count]

            let logURL = directory.appendingPathComponent(String(format: "trained-verify-%03d-seed-%llu.jsonl", i, seed))
            let writer = try MatchLogWriter(fileURL: logURL)

            let pBot = HRLPlayerController(difficulty: pTier, network: net, seed: seed &+ 17)
            let gBot = HRLPlayerController(difficulty: gTier, network: net, seed: seed &+ 31)

            var (env, _) = try HeadlessEnvironment.start(
                configuration: MatchConfiguration(
                    purpleController: .ai,
                    greenController: .ai,
                    purpleAIDifficulty: pTier,
                    greenAIDifficulty: gTier,
                    compassPlayer: i % 2 == 0 ? .purple : .green,
                    waveTileMode: waveMode,
                    seed: seed
                ),
                purplePolicy: pTier.rawValue,
                greenPolicy: gTier.rawValue,
                logWriter: writer
            )

            while !env.isDone {
                guard let actor = env.state.currentActor else { break }
                let bot = actor == .purple ? pBot : gBot
                let action = bot.chooseActionSync(in: env.state, legalActions: env.legalActions)
                _ = try env.step(action: action)
            }
            try writer.close()

            let report = try MatchLogVerifier.verify(fileURL: logURL)
            guard report.isValid else {
                throw NSError(
                    domain: "TwinTrailsTrainer",
                    code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "Verification log \(logURL.lastPathComponent) failed: \(report.failure?.localizedDescription ?? "unknown")"]
                )
            }
            verified += 1
        }
        return verified
    }

    private func nextUnitFloat() -> Float {
        Float(rng.next() & 0x00FF_FFFF) / Float(0x0100_0000)
    }
}
