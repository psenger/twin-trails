import Foundation
import TwinTrailsEngine

/// Baseline AI controllers (`random` and `heuristic`) that operate strictly on fair `PlayerObservation`s.
public final class BaselineBot: PlayerController, @unchecked Sendable {
    public enum Strategy: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
        case random
        case heuristic
    }

    public let strategy: Strategy
    public var kind: PlayerControllerKind { .ai }

    private let lock = NSLock()
    private var rng: SeededRNG

    public init(strategy: Strategy, seed: UInt64 = 1) {
        self.strategy = strategy
        self.rng = SeededRNG(seed: seed)
    }

    public func chooseAction(in state: GameState, legalActions: [GameAction]) async -> GameAction {
        chooseActionSync(in: state, legalActions: legalActions)
    }

    public func chooseActionSync(in state: GameState, legalActions: [GameAction]) -> GameAction {
        let observation = ObservationEncoder.observe(state: state)
        return chooseActionSync(observation: observation, legalActions: legalActions, topology: state.topology)
    }

    public func chooseActionSync(
        observation: PlayerObservation,
        legalActions: [GameAction],
        topology: BoardTopology = .standard
    ) -> GameAction {
        precondition(!legalActions.isEmpty, "BaselineBot cannot choose from an empty legalActions array.")
        if legalActions.count == 1 {
            return legalActions[0]
        }

        switch strategy {
        case .random:
            return chooseRandom(legalActions: legalActions)
        case .heuristic:
            return chooseHeuristic(observation: observation, legalActions: legalActions, topology: topology)
        }
    }

    private func chooseRandom(legalActions: [GameAction]) -> GameAction {
        // Avoid pure no-op stalls so random simulations always complete briskly.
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
        return withRNG { rng in
            pool.randomElement(using: &rng) ?? pool[0]
        }
    }

    private func chooseHeuristic(
        observation: PlayerObservation,
        legalActions: [GameAction],
        topology: BoardTopology
    ) -> GameAction {
        var bestScore = -Double.infinity
        var bestActions: [GameAction] = []

        for action in legalActions {
            let score = scoreAction(action, observation: observation, topology: topology)
            if score > bestScore + 1e-9 {
                bestScore = score
                bestActions = [action]
            } else if abs(score - bestScore) <= 1e-9 {
                bestActions.append(action)
            }
        }

        if bestActions.count == 1 {
            return bestActions[0]
        }
        return withRNG { rng in
            bestActions.randomElement(using: &rng) ?? legalActions[0]
        }
    }

    private func scoreAction(
        _ action: GameAction,
        observation: PlayerObservation,
        topology: BoardTopology
    ) -> Double {
        let me = observation.selfState
        let opp = observation.opponentState

        switch action {
        case .rollDice:
            return 1.0

        case .selectDie(let character):
            guard let die = observation.dice.first(where: { $0.character == character }) else { return 0 }
            switch character {
            case .pilgrim:
                return estimatePilgrimDieValue(dieValue: die.value, observation: observation, topology: topology)
            case .merchant:
                return estimateMerchantDieValue(dieValue: die.value, observation: observation, topology: topology)
            case .artist:
                return estimateArtistDieValue(dieValue: die.value, observation: observation, topology: topology)
            }

        case .movePilgrim(let coastalNodeID):
            return evaluateCoastalNode(coastalNodeID, observation: observation, topology: topology)

        case .moveMerchant(let path):
            guard let dest = path.last else { return -10 }
            return evaluateMerchantDestination(dest, observation: observation, topology: topology)

        case .moveArtist(let path):
            guard let dest = path.last else { return -10 }
            return evaluateArtistPath(path, destination: dest, observation: observation, topology: topology)

        case .resolvePilgrimSpace:
            if case .awaitingSpaceAction(_, .pilgrimConfirm(let nodeID), _, _) = observation.phase {
                return 20.0 + evaluateCoastalNode(nodeID, observation: observation, topology: topology)
            }
            return 15.0

        case .skipSpaceAction:
            return -10.0

        case .claimOrStealWaveTile(let kind):
            guard let tile = observation.waveTiles.first(where: { $0.kind == kind }) else { return 1.0 }
            var score = 8.0
            if tile.owner == .player(opp.color) {
                score += 4.0 // Stealing from opponent denies their bonus.
            }
            switch tile.power {
            case .robustMerchant, .craftyMerchant:
                score += 3.0
            case .inspiredArtist, .proficientArtist:
                score += Double(me.faceDownCount + me.faceUpCount) * 0.35
            case .tranquilPilgrim, .hastyPilgrim:
                score += 2.0
            }
            return score

        case .discardOverflowWare(let ware):
            // Discard the Ware with the lowest best Boutique price.
            let bestPrice = bestBoutiquePrice(for: ware, boutiques: observation.boutiques)
            return -Double(bestPrice)

        case .drawMountainWares:
            let freeSlots = me.wareCapacity - me.wares.count
            return freeSlots > 0 ? 18.0 : -5.0

        case .keepDrawnWares(let indices):
            guard case .awaitingSpaceAction(_, .mountainTownKeepWares(_, let drawnOpt, _, _), _, _) = observation.phase,
                  let drawn = drawnOpt else {
                return Double(indices.count)
            }
            var total = 0.0
            for idx in indices where idx >= 0 && idx < drawn.count {
                let ware = drawn[idx]
                let price = bestBoutiquePrice(for: ware, boutiques: observation.boutiques)
                // Slight bonus for matching wares we already carry (bulk sale synergy).
                let existingSame = me.wares.filter { $0 == ware }.count
                total += Double(price) + Double(existingSame) * 0.6 + 1.0
            }
            return total

        case .sellWares(let quantity):
            if case .awaitingSpaceAction(_, .coastalTownSellWares(_, _, let price, _), _, _) = observation.phase {
                let coinsEarned = quantity * price
                let projectedCoins = me.coins + coinsEarned
                let slabs = projectedCoins / BoardTopology.coinsPerGoldSlab
                return Double(coinsEarned) * 2.0 + Double(slabs) * 12.0
            }
            return Double(quantity) * 5.0

        case .artistPaint:
            if case .awaitingSpaceAction(_, .artistActionChoice(_, _, let flipCount), _, _) = observation.phase {
                return Double(flipCount) * 4.5 + (me.faceUpCount == 0 ? 4.0 : 0.0)
            }
            return 4.0

        case .artistGift(let count):
            let currentCulture = culturePoints(forGiftedCount: me.giftedCount)
            let nextCulture = culturePoints(forGiftedCount: me.giftedCount + count)
            let vpGain = nextCulture - currentCulture
            return Double(vpGain) * 5.0 + Double(count) * 6.0

        case .spendHotSpring:
            if case .awaitingHotSpringDecision(_, let lastDie) = observation.phase {
                switch lastDie.character {
                case .pilgrim:
                    return estimatePilgrimDieValue(dieValue: lastDie.value, observation: observation, topology: topology)
                case .merchant:
                    return estimateMerchantDieValue(dieValue: lastDie.value, observation: observation, topology: topology)
                case .artist:
                    return estimateArtistDieValue(dieValue: lastDie.value, observation: observation, topology: topology)
                }
            }
            return 5.0

        case .declineHotSpring:
            return 3.5
        }
    }

    private func estimatePilgrimDieValue(
        dieValue: Int,
        observation: PlayerObservation,
        topology: BoardTopology
    ) -> Double {
        let me = observation.selfState
        let opp = observation.opponentState
        let count = topology.coastalNodes.count
        var steps = dieValue
        if hasPower(.tranquilPilgrim, owner: me.color, in: observation) {
            steps = max(1, steps - 1)
        } else if hasPower(.hastyPilgrim, owner: me.color, in: observation) {
            steps += 1
        }
        var current = (me.pilgrimNodeID + steps) % count
        // Skip occupied spaces clockwise.
        for _ in 0..<count {
            if !isCoastalOccupied(current, observation: observation, topology: topology) {
                break
            }
            current = (current + 1) % count
        }
        _ = opp
        return evaluateCoastalNode(current, observation: observation, topology: topology)
    }

    private func evaluateCoastalNode(
        _ nodeID: Int,
        observation: PlayerObservation,
        topology: BoardTopology
    ) -> Double {
        let me = observation.selfState
        let node = topology.coastalNode(nodeID)
        switch node.kind {
        case .temple:
            if me.templeTrack >= BoardTopology.templeMax { return 0.0 }
            let vpGain = (me.templeTrack + 1) * me.gardenTrack - me.score.faith
            return Double(vpGain) * 2.5 + 3.0
        case .garden:
            if me.gardenTrack >= BoardTopology.gardenMax { return 0.0 }
            let vpGain = me.templeTrack * (me.gardenTrack + 1) - me.score.faith
            return Double(vpGain) * 2.5 + 3.0
        case .coastalTown(let townIndex):
            let coins = townIndex < observation.boutiques.count ? observation.boutiques[townIndex].value : 2
            let slabsGained = (me.coins + coins) / BoardTopology.coinsPerGoldSlab
            return Double(coins) * 1.4 + Double(slabsGained) * 8.0
        case .hotSpring:
            return observation.hotSpringOwner == .player(me.color) ? 1.0 : 8.5
        case .seashore:
            if observation.waveTiles.isEmpty { return 0.0 }
            let ownedByMe = observation.waveTiles.filter { $0.owner == .player(me.color) }.count
            return ownedByMe >= 3 ? 0.0 : 7.5
        }
    }

    private func estimateMerchantDieValue(
        dieValue: Int,
        observation: PlayerObservation,
        topology: BoardTopology
    ) -> Double {
        let me = observation.selfState
        // BFS exact-step paths matching engine rules using only public observation.
        let destinations = reachableMerchantDestinations(from: me.merchantNodeID, steps: dieValue, observation: observation, topology: topology)
        guard !destinations.isEmpty else { return -2.0 }
        return destinations.map { evaluateMerchantDestination($0, observation: observation, topology: topology) }.max() ?? 0.0
    }

    private func evaluateMerchantDestination(
        _ dest: MerchantNodeID,
        observation: PlayerObservation,
        topology: BoardTopology
    ) -> Double {
        let me = observation.selfState
        switch dest {
        case .coastalTown(let townIndex):
            guard townIndex < observation.boutiques.count else { return 0.0 }
            let boutique = observation.boutiques[townIndex]
            let count = me.wares.filter { $0 == boutique.ware }.count
            if count == 0 { return 0.5 }
            let bonus = hasPower(.craftyMerchant, owner: me.color, in: observation) ? 1 : 0
            let coins = count * (boutique.value + bonus)
            let slabsGained = (me.coins + coins) / BoardTopology.coinsPerGoldSlab
            return Double(coins) * 2.1 + Double(slabsGained) * 10.0
        case .mountainTown(let mtID):
            let freeSlots = me.wareCapacity - me.wares.count
            if freeSlots <= 0 || observation.wareBagRemainingCount == 0 { return 0.2 }
            let drawVal = topology.mountainTown(mtID).drawValue + (hasPower(.robustMerchant, owner: me.color, in: observation) ? 1 : 0)
            return Double(min(drawVal, freeSlots)) * 3.2 + Double(drawVal) * 0.6
        }
    }

    private func estimateArtistDieValue(
        dieValue: Int,
        observation: PlayerObservation,
        topology: BoardTopology
    ) -> Double {
        let me = observation.selfState
        let paths = reachableArtistPaths(from: me.artistRegionID, steps: dieValue, topology: topology)
        return paths.map { path in
            evaluateArtistPath(path, destination: path.last ?? me.artistRegionID, observation: observation, topology: topology)
        }.max() ?? 0.0
    }

    private func evaluateArtistPath(
        _ path: [Int],
        destination: Int,
        observation: PlayerObservation,
        topology: BoardTopology
    ) -> Double {
        let me = observation.selfState
        let inspired = hasPower(.inspiredArtist, owner: me.color, in: observation)

        let giftCount = maxPublicGiftCount(path: path, destination: destination, me: me, inspired: inspired, topology: topology)
        let giftScore: Double
        if giftCount > 0 {
            let vpGain = culturePoints(forGiftedCount: me.giftedCount + giftCount) - culturePoints(forGiftedCount: me.giftedCount)
            giftScore = Double(vpGain) * 3.5 + Double(giftCount) * 4.0
        } else {
            giftScore = 0.0
        }

        let paintScore: Double
        if me.faceDownCount > 0 {
            let meeples = countMeeplesInOrBordering(regionID: destination, observation: observation, topology: topology)
            let bonus = hasPower(.proficientArtist, owner: me.color, in: observation) ? 1 : 0
            let flips = min(me.faceDownCount, meeples + bonus)
            paintScore = Double(flips) * 2.5 + (me.faceUpCount == 0 ? 3.0 : 0.0)
        } else {
            paintScore = 0.0
        }

        return max(giftScore, paintScore)
    }

    private func maxPublicGiftCount(
        path: [Int],
        destination: Int,
        me: ObservedPlayerState,
        inspired: Bool,
        topology: BoardTopology
    ) -> Int {
        let faceUpTiles = me.paintingTiles.filter { $0.state == .faceUp }
        guard let firstLandscape = faceUpTiles.first?.landscape else { return 0 }
        if !inspired {
            return topology.region(destination).landscape == firstLandscape ? 1 : 0
        }
        var remainingRegions = path
        var count = 0
        for tile in faceUpTiles {
            guard let tileLandscape = tile.landscape else { break }
            if let matchIdx = remainingRegions.firstIndex(where: { topology.region($0).landscape == tileLandscape }) {
                remainingRegions.remove(at: matchIdx)
                count += 1
            } else {
                break
            }
        }
        return count
    }

    private func countMeeplesInOrBordering(
        regionID: Int,
        observation: PlayerObservation,
        topology: BoardTopology
    ) -> Int {
        var total = 0
        for p in [observation.selfState, observation.opponentState] {
            if topology.coastalNode(p.pilgrimNodeID).borderingRegions.contains(regionID) {
                total += 1
            }
            if topology.borderingRegions(of: p.merchantNodeID).contains(regionID) {
                total += 1
            }
            if p.artistRegionID == regionID {
                total += 1
            }
        }
        return total
    }

    private func reachableMerchantDestinations(
        from start: MerchantNodeID,
        steps: Int,
        observation: PlayerObservation,
        topology: BoardTopology
    ) -> [MerchantNodeID] {
        var results: Set<MerchantNodeID> = []
        func dfs(current: MerchantNodeID, visited: Set<MerchantNodeID>, remaining: Int) {
            if remaining == 0 {
                if case .coastalTown(let townIdx) = current,
                   isCoastalTownOccupied(townIdx, observation: observation, topology: topology) {
                    return
                }
                results.insert(current)
                return
            }
            for neighbor in topology.orangeNeighbors(of: current) where !visited.contains(neighbor) {
                var nextVisited = visited
                nextVisited.insert(neighbor)
                dfs(current: neighbor, visited: nextVisited, remaining: remaining - 1)
            }
        }
        dfs(current: start, visited: [start], remaining: steps)
        return Array(results)
    }

    private func reachableArtistPaths(
        from start: Int,
        steps: Int,
        topology: BoardTopology
    ) -> [[Int]] {
        var results: [[Int]] = []
        func dfs(current: Int, path: [Int], remaining: Int) {
            if remaining == 0 {
                results.append(path)
                return
            }
            for neighbor in topology.region(current).adjacentRegions where !path.contains(neighbor) {
                dfs(current: neighbor, path: path + [neighbor], remaining: remaining - 1)
            }
        }
        dfs(current: start, path: [], remaining: steps)
        return results
    }

    private func isCoastalOccupied(_ coastalNodeID: Int, observation: PlayerObservation, topology: BoardTopology) -> Bool {
        if observation.selfState.pilgrimNodeID == coastalNodeID || observation.opponentState.pilgrimNodeID == coastalNodeID {
            return true
        }
        if let townIdx = topology.coastalNode(coastalNodeID).coastalTownIndex {
            let mNode = MerchantNodeID.coastalTown(townIdx)
            if observation.selfState.merchantNodeID == mNode || observation.opponentState.merchantNodeID == mNode {
                return true
            }
        }
        return false
    }

    private func isCoastalTownOccupied(_ townIndex: Int, observation: PlayerObservation, topology: BoardTopology) -> Bool {
        isCoastalOccupied(topology.coastalNodeID(forCoastalTown: townIndex), observation: observation, topology: topology)
    }

    private func hasPower(_ power: WaveTilePower, owner: PlayerColor, in observation: PlayerObservation) -> Bool {
        observation.waveTiles.contains { $0.owner == .player(owner) && $0.power == power }
    }

    private func bestBoutiquePrice(for ware: WareType, boutiques: [BoutiqueToken]) -> Int {
        boutiques.filter { $0.ware == ware }.map(\.value).max() ?? 2
    }

    private func culturePoints(forGiftedCount count: Int) -> Int {
        guard count > 0 else { return 0 }
        let idx = min(count, BoardTopology.artistSlotPoints.count) - 1
        return BoardTopology.artistSlotPoints[idx]
    }

    private func withRNG<T>(_ body: (inout SeededRNG) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(&rng)
    }
}
