import Foundation
import TwinTrailsEngine

/// Five-level HRL Manager–Worker `PlayerController` operating strictly on fair `PlayerObservation`s.
public final class HRLPlayerController: PlayerController, @unchecked Sendable {
    public let difficulty: AIDifficulty
    public let network: HRLNetwork
    public let usesBundledWeights: Bool
    public var kind: PlayerControllerKind { .ai }

    private let lock = NSLock()
    private var rng: SeededRNG
    private var lastGoalTurnNumber: Int?
    private var lastGoalPerspective: PlayerColor?
    private var activeGoal: ManagerGoal = .contestBoard

    /// Creates an HRL controller using explicit weights.
    public init(
        difficulty: AIDifficulty,
        weights: HRLWeights,
        seed: UInt64 = 1,
        usesBundledWeights: Bool = false
    ) throws {
        self.difficulty = difficulty
        self.network = try HRLNetwork(weights: weights)
        self.usesBundledWeights = usesBundledWeights
        self.rng = SeededRNG(seed: seed)
    }

    /// Creates an HRL controller using an already-validated `HRLNetwork`.
    public init(
        difficulty: AIDifficulty,
        network: HRLNetwork,
        seed: UInt64 = 1,
        usesBundledWeights: Bool = false
    ) {
        self.difficulty = difficulty
        self.network = network
        self.usesBundledWeights = usesBundledWeights
        self.rng = SeededRNG(seed: seed)
    }

    /// Creates an HRL controller backed by the bundled `hrl-weights.json` (falling back to deterministic
    /// Xavier weights only if no bundled file is present yet).
    public static func bundled(
        difficulty: AIDifficulty,
        seed: UInt64 = UInt64.random(in: 1...UInt64.max)
    ) -> HRLPlayerController {
        if let weights = try? HRLWeights.loadBundled(),
           let net = try? HRLNetwork(weights: weights) {
            return HRLPlayerController(
                difficulty: difficulty,
                network: net,
                seed: seed,
                usesBundledWeights: true
            )
        }
        let fallback = HRLWeights.xavierInitialized(seed: 2026)
        return HRLPlayerController(
            difficulty: difficulty,
            network: HRLNetwork(validatedWeights: fallback),
            seed: seed,
            usesBundledWeights: false
        )
    }

    /// Current Manager goal guiding the Worker for the active turn.
    public var currentManagerGoal: ManagerGoal {
        lock.lock()
        defer { lock.unlock() }
        return activeGoal
    }

    /// Resets turn-level goal memory between matches.
    public func resetTurnMemory() {
        lock.lock()
        defer { lock.unlock() }
        lastGoalTurnNumber = nil
        lastGoalPerspective = nil
        activeGoal = .contestBoard
    }

    public func chooseAction(in state: GameState, legalActions: [GameAction]) async -> GameAction {
        chooseActionSync(in: state, legalActions: legalActions)
    }

    public func chooseActionSync(in state: GameState, legalActions: [GameAction]) -> GameAction {
        let observation = ObservationEncoder.observe(state: state)
        return chooseActionSync(observation: observation, legalActions: legalActions, topology: state.topology)
    }

    /// Chooses a legal action using strictly public information from `PlayerObservation`.
    public func chooseActionSync(
        observation: PlayerObservation,
        legalActions: [GameAction],
        topology: BoardTopology = .standard
    ) -> GameAction {
        precondition(!legalActions.isEmpty, "HRLPlayerController cannot choose from empty legalActions.")
        if legalActions.count == 1 {
            return legalActions[0]
        }

        let obsFeatures = ObservationEncoder.encodeFeatures(observation, topology: topology)
        let goal = resolveTurnGoal(observation: observation, obsFeatures: obsFeatures)

        let calibration = Self.calibration(for: difficulty)

        // Exploration branch for lower difficulties (Grasshopper / Deshi), biased away from pure stalls.
        if calibration.epsilon > 0.0 {
            let roll = withLock { rng in
                Float(rng.next() & 0x00FF_FFFF) / Float(0x0100_0000)
            }
            if roll < calibration.epsilon {
                return chooseExploratoryAction(legalActions: legalActions)
            }
        }

        let actionFeaturesList = legalActions.map {
            ActionFeatureEncoder.encode(action: $0, observation: observation, topology: topology)
        }
        let workerOut = network.forwardWorker(
            observationFeatures: obsFeatures,
            goal: goal,
            actionFeaturesList: actionFeaturesList,
            computeValue: false
        )

        if difficulty == .sensei {
            return chooseSenseiWithPublicLookahead(
                observation: observation,
                legalActions: legalActions,
                workerLogits: workerOut.logits,
                goal: goal,
                topology: topology
            )
        }

        if calibration.temperature <= 1e-5 {
            let bestIdx = HRLNetwork.argmax(workerOut.logits)
            return legalActions[bestIdx]
        }

        let probs = HRLNetwork.softmax(workerOut.logits, temperature: calibration.temperature)
        let sampledIdx = withLock { rng in
            HRLNetwork.sampleCategorical(probs, using: &rng)
        }
        return legalActions[sampledIdx]
    }

    // MARK: - Difficulty Calibration

    public struct DifficultyCalibration: Equatable, Sendable {
        public let temperature: Float
        public let epsilon: Float
        public let managerTemperature: Float
        public let usePublicLookahead: Bool
    }

    public static func calibration(for difficulty: AIDifficulty) -> DifficultyCalibration {
        switch difficulty {
        case .grasshopper:
            return DifficultyCalibration(temperature: 2.5, epsilon: 0.45, managerTemperature: 2.5, usePublicLookahead: false)
        case .deshi:
            return DifficultyCalibration(temperature: 1.4, epsilon: 0.20, managerTemperature: 1.4, usePublicLookahead: false)
        case .tabibito:
            return DifficultyCalibration(temperature: 0.75, epsilon: 0.0, managerTemperature: 0.75, usePublicLookahead: false)
        case .takumi:
            return DifficultyCalibration(temperature: 0.25, epsilon: 0.0, managerTemperature: 0.25, usePublicLookahead: false)
        case .sensei:
            return DifficultyCalibration(temperature: 0.0, epsilon: 0.0, managerTemperature: 0.0, usePublicLookahead: true)
        }
    }

    // MARK: - Turn-Level Manager Goal Selection

    private func resolveTurnGoal(observation: PlayerObservation, obsFeatures: [Float]) -> ManagerGoal {
        // Do not commit a turn goal during a forced roll phase before dice values are visible.
        if case .awaitingRoll = observation.phase {
            return currentManagerGoal
        }

        lock.lock()
        let needsNewGoal = (lastGoalTurnNumber != observation.turnNumber)
            || (lastGoalPerspective != observation.perspective)
        let existingGoal = activeGoal
        lock.unlock()

        if !needsNewGoal {
            return existingGoal
        }

        let mgrOut = network.forwardManager(observationFeatures: obsFeatures)
        let cal = Self.calibration(for: difficulty)
        let selectedGoal: ManagerGoal

        if cal.managerTemperature <= 1e-5 {
            selectedGoal = ManagerGoal.fromIndex(HRLNetwork.argmax(mgrOut.logits))
        } else {
            let probs = HRLNetwork.softmax(mgrOut.logits, temperature: cal.managerTemperature)
            let idx = withLock { rng in
                HRLNetwork.sampleCategorical(probs, using: &rng)
            }
            selectedGoal = ManagerGoal.fromIndex(idx)
        }

        lock.lock()
        lastGoalTurnNumber = observation.turnNumber
        lastGoalPerspective = observation.perspective
        activeGoal = selectedGoal
        lock.unlock()

        return selectedGoal
    }

    // MARK: - Exploratory Action (Grasshopper / Deshi)

    private func chooseExploratoryAction(legalActions: [GameAction]) -> GameAction {
        let productive = legalActions.filter { action in
            switch action {
            case .skipSpaceAction:
                return false
            case .keepDrawnWares(let indices):
                return !indices.isEmpty
            default:
                return true
            }
        }
        let pool = productive.isEmpty ? legalActions : productive
        return withLock { rng in
            pool.randomElement(using: &rng) ?? pool[0]
        }
    }

    // MARK: - Sensei Public-Information-Only 1-Pick Lookahead

    private func chooseSenseiWithPublicLookahead(
        observation: PlayerObservation,
        legalActions: [GameAction],
        workerLogits: [Float],
        goal: ManagerGoal,
        topology: BoardTopology
    ) -> GameAction {
        // Rank candidates by Worker logit and expand top K (up to 6).
        let rankedIndices = legalActions.indices.sorted { workerLogits[$0] > workerLogits[$1] }
        let candidateIndices = Array(rankedIndices.prefix(6))

        let meanLogit = workerLogits.reduce(0.0, +) / Float(max(workerLogits.count, 1))
        let baseState = Self.makePublicOnlySimulationState(from: observation, topology: topology)
        let baseMargin = Float(observation.selfState.score.total - observation.opponentState.score.total)
        let baseResources = Self.publicResourceScore(observation: observation)

        var bestIdx = candidateIndices[0]
        var bestTotalScore = -Float.infinity

        for idx in candidateIndices {
            let action = legalActions[idx]
            let centeredLogit = workerLogits[idx] - meanLogit

            // Do not roll out stochastic hidden-information draws/flips via synthetic RNG;
            // evaluate their expected public value directly from ActionFeatureEncoder + Worker logit.
            if Self.isStochasticHiddenAction(action) {
                let feats = ActionFeatureEncoder.encode(action: action, observation: observation, topology: topology)
                let expectedImmediate = feats[39] * 2.5
                let total = 0.55 * centeredLogit + expectedImmediate
                if total > bestTotalScore {
                    bestTotalScore = total
                    bestIdx = idx
                }
                continue
            }

            guard let afterFirst = try? GameReducer.apply(action, to: baseState) else {
                if centeredLogit > bestTotalScore {
                    bestTotalScore = centeredLogit
                    bestIdx = idx
                }
                continue
            }

            // Greedily complete deterministic sub-steps belonging to the same single pick
            // (e.g., selectDie -> move -> resolveSpaceAction), stopping before opponent acts or any stochastic draw/flip.
            var simState = afterFirst
            let startPick = observation.currentPickIndex
            let startTurn = observation.turnNumber
            let perspective = observation.perspective
            var stochasticBonus: Float = 0.0

            for _ in 0..<3 {
                if case .gameOver = simState.phase { break }
                guard simState.currentActor == perspective,
                      simState.turnNumber == startTurn,
                      simState.currentPickIndex == startPick else {
                    break
                }
                let nextLegal = LegalActionGenerator.legalActions(in: simState)
                guard !nextLegal.isEmpty else { break }

                let simObs = ObservationEncoder.observe(state: simState, for: perspective)
                let nextAction: GameAction
                if nextLegal.count == 1 {
                    nextAction = nextLegal[0]
                } else {
                    let simObsFeats = ObservationEncoder.encodeFeatures(simObs, topology: topology)
                    let nextActFeats = nextLegal.map {
                        ActionFeatureEncoder.encode(action: $0, observation: simObs, topology: topology)
                    }
                    let nextOut = network.forwardWorker(
                        observationFeatures: simObsFeats,
                        goal: goal,
                        actionFeaturesList: nextActFeats,
                        computeValue: false
                    )
                    nextAction = nextLegal[HRLNetwork.argmax(nextOut.logits)]
                }

                if Self.isStochasticHiddenAction(nextAction) {
                    let feats = ActionFeatureEncoder.encode(action: nextAction, observation: simObs, topology: topology)
                    stochasticBonus += feats[39] * 2.2
                    break
                }

                guard let advanced = try? GameReducer.apply(nextAction, to: simState) else { break }
                simState = advanced
            }

            let finalObs = ObservationEncoder.observe(state: simState, for: perspective)
            let finalFeats = ObservationEncoder.encodeFeatures(finalObs, topology: topology)
            let valueEst: Float
            if case .gameOver(let summary) = finalObs.phase {
                valueEst = IntrinsicRewardCalculator.terminalOutcomeReward(summary: summary, for: perspective) * 3.0
            } else {
                valueEst = network.managerValue(observationFeatures: finalFeats)
            }

            let marginDelta = Float(finalObs.selfState.score.total - finalObs.opponentState.score.total) - baseMargin
            let resourceDelta = Self.publicResourceScore(observation: finalObs) - baseResources

            let totalScore = 0.40 * centeredLogit
                + 0.35 * valueEst
                + 0.25 * marginDelta
                + 0.15 * resourceDelta
                + stochasticBonus

            if totalScore > bestTotalScore {
                bestTotalScore = totalScore
                bestIdx = idx
            }
        }

        return legalActions[bestIdx]
    }

    private static func isStochasticHiddenAction(_ action: GameAction) -> Bool {
        switch action {
        case .rollDice, .drawMountainWares, .artistPaint:
            return true
        default:
            return false
        }
    }

    private static func publicResourceScore(observation: PlayerObservation) -> Float {
        let me = observation.selfState
        let opp = observation.opponentState

        var myWareVal: Float = 0
        for w in me.wares {
            let bestPrice = observation.boutiques.filter { $0.ware == w }.map(\.value).max() ?? 2
            myWareVal += Float(bestPrice) * 0.45
        }
        let myWaves = observation.waveTiles.filter { $0.owner == .player(me.color) }.count
        let oppWaves = observation.waveTiles.filter { $0.owner == .player(opp.color) }.count
        let hotSpringScore: Float = observation.hotSpringOwner == .player(me.color) ? 2.5 : (observation.hotSpringOwner == .player(opp.color) ? -1.5 : 0.0)

        return Float(me.coins) * 0.35
            + myWareVal
            + Float(me.faceUpCount) * 1.1
            + Float(me.templeTrack + me.gardenTrack) * 0.6
            + Float(myWaves - oppWaves) * 2.2
            + hotSpringScore
    }

    /// Reconstructs a sanitized `GameState` strictly from `PlayerObservation`.
    /// Never accesses the real `SeededRNG`, real `wareBag` order, or real face-down Painting landscapes.
    private static func makePublicOnlySimulationState(
        from obs: PlayerObservation,
        topology: BoardTopology
    ) -> GameState {
        func reconstructPlayer(_ p: ObservedPlayerState) -> PlayerState {
            // Face-down tiles get a fixed neutral placeholder landscape; deterministic lookahead never flips them.
            let tiles = p.paintingTiles.map { t in
                PaintingTile(id: t.id, landscape: t.landscape ?? .mountain, state: t.state)
            }
            return PlayerState(
                color: p.color,
                pilgrimNodeID: p.pilgrimNodeID,
                merchantNodeID: p.merchantNodeID,
                artistRegionID: p.artistRegionID,
                templeTrack: p.templeTrack,
                gardenTrack: p.gardenTrack,
                coins: p.coins,
                wares: p.wares,
                goldSlabs: p.goldSlabs,
                paintingTiles: tiles
            )
        }

        let purpleObs = obs.perspective == .purple ? obs.selfState : obs.opponentState
        let greenObs = obs.perspective == .green ? obs.selfState : obs.opponentState

        // Reconstruct an unordered canonical bag from public counts only (never real draw order).
        var canonicalBag: [WareType] = []
        for ware in WareType.allCases {
            let count = obs.wareBagCounts.count(for: ware)
            if count > 0 {
                canonicalBag.append(contentsOf: Array(repeating: ware, count: count))
            }
        }

        let enginePhase: GamePhase
        switch obs.phase {
        case .awaitingRoll(let active):
            enginePhase = .awaitingRoll(activePlayer: active)
        case .awaitingDieSelection(let acting, let pickIndex):
            enginePhase = .awaitingDieSelection(actingPlayer: acting, pickIndex: pickIndex)
        case .awaitingDestination(let acting, let die, let isHotSpringRepeat):
            enginePhase = .awaitingDestination(actingPlayer: acting, die: die, isHotSpringRepeat: isHotSpringRepeat)
        case .awaitingSpaceAction(let acting, let pending, let die, let isHotSpringRepeat):
            let enginePending: PendingSpaceAction
            switch pending {
            case .pilgrimConfirm(let nodeID):
                enginePending = .pilgrimConfirm(coastalNodeID: nodeID)
            case .seashoreWaveChoice(let kinds):
                enginePending = .seashoreWaveChoice(availableKinds: kinds)
            case .robustMerchantOverflowDiscard(let affected):
                enginePending = .robustMerchantOverflowDiscard(
                    affectedPlayer: affected,
                    resumeActor: acting,
                    resumeDie: die,
                    resumeWasHotSpring: isHotSpringRepeat
                )
            case .mountainTownConfirm(let mtID, let drawCount):
                enginePending = .mountainTownConfirm(mountainTownID: mtID, drawCount: drawCount)
            case .mountainTownKeepWares(let mtID, let drawnOpt, _, let maxKeep):
                enginePending = .mountainTownKeepWares(
                    mountainTownID: mtID,
                    drawnWares: drawnOpt ?? [],
                    maxKeep: maxKeep
                )
            case .coastalTownSellWares(let townIdx, let wareType, let price, let maxQty):
                enginePending = .coastalTownSellWares(
                    townIndex: townIdx,
                    wareType: wareType,
                    pricePerWare: price,
                    maxQuantity: maxQty
                )
            case .artistActionChoice(let regionID, let visitedPath, let flipCount):
                enginePending = .artistActionChoice(
                    regionID: regionID,
                    visitedPath: visitedPath,
                    paintFlipCount: flipCount
                )
            }
            enginePhase = .awaitingSpaceAction(
                actingPlayer: acting,
                pending: enginePending,
                die: die,
                isHotSpringRepeat: isHotSpringRepeat
            )
        case .awaitingHotSpringDecision(let acting, let lastDie):
            enginePhase = .awaitingHotSpringDecision(actingPlayer: acting, lastDie: lastDie)
        case .gameOver(let summary):
            enginePhase = .gameOver(summary: summary)
        }

        return GameState(
            configuration: MatchConfiguration(waveTileMode: obs.waveTileMode, seed: 0),
            topology: topology,
            rng: SeededRNG(seed: 0),
            turnNumber: obs.turnNumber,
            activePlayer: obs.activePlayer,
            currentPickIndex: obs.currentPickIndex,
            phase: enginePhase,
            dice: obs.dice,
            purple: reconstructPlayer(purpleObs),
            green: reconstructPlayer(greenObs),
            boutiques: obs.boutiques,
            wareBag: canonicalBag,
            waveTiles: obs.waveTiles,
            hotSpringOwner: obs.hotSpringOwner,
            hotSpringEligiblePlayerThisTurn: obs.hotSpringEligiblePlayerThisTurn,
            bankGoldSlabsRemaining: obs.bankGoldSlabsRemaining,
            endgameTriggered: obs.endgameTriggered,
            endgameTriggerReason: nil,
            moveLog: []
        )
    }

    private func withLock<T>(_ body: (inout SeededRNG) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(&rng)
    }
}
