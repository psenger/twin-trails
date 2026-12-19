import Foundation
import TwinTrailsEngine

/// Encodes a candidate legal `GameAction` into a fixed-length numeric feature vector
/// using strictly fair public information from `PlayerObservation`.
public enum ActionFeatureEncoder {
    /// 16 action-kind one-hot + 3 character one-hot + 21 rule-grounded signals = 40 features.
    public static let featureDimension: Int = 40

    public static func encode(
        action: GameAction,
        observation: PlayerObservation,
        topology: BoardTopology = .standard
    ) -> [Float] {
        var f = [Float](repeating: 0.0, count: featureDimension)

        let me = observation.selfState
        let opp = observation.opponentState

        // 0...15: Action kind one-hot
        f[actionKindIndex(action)] = 1.0

        // 16...18: Character affinity one-hot (pilgrim, merchant, artist)
        if let character = characterAffinity(of: action, observation: observation) {
            switch character {
            case .pilgrim: f[16] = 1.0
            case .merchant: f[17] = 1.0
            case .artist: f[18] = 1.0
            }
        }

        // 19...39: Rule-grounded public signals
        var faithVP: Float = 0
        var commerceVP: Float = 0
        var cultureVP: Float = 0
        var coinDelta: Float = 0
        var slabDelta: Float = 0
        var wareDelta: Float = 0
        var wareQuality: Float = 0
        var wareSynergy: Float = 0
        var paintFlips: Float = 0
        var paintGifts: Float = 0
        var claimsWave: Float = 0
        var stealsWave: Float = 0
        var claimsHotSpring: Float = 0
        var spendsHotSpring: Float = 0
        var blocksOrDenies: Float = 0
        var destTemple: Float = 0
        var destGarden: Float = 0
        var destCoastalTown: Float = 0
        var destMountainTown: Float = 0
        var isProductive: Float = 1.0
        var overallValue: Float = 0

        switch action {
        case .rollDice:
            overallValue = 1.0

        case .selectDie(let character):
            if let die = observation.dice.first(where: { $0.character == character }) {
                switch character {
                case .pilgrim:
                    let dest = predictedPilgrimDestination(dieValue: die.value, observation: observation, topology: topology)
                    fillCoastalDestinationSignals(
                        nodeID: dest,
                        observation: observation,
                        topology: topology,
                        faithVP: &faithVP,
                        commerceVP: &commerceVP,
                        coinDelta: &coinDelta,
                        slabDelta: &slabDelta,
                        claimsWave: &claimsWave,
                        stealsWave: &stealsWave,
                        claimsHotSpring: &claimsHotSpring,
                        blocksOrDenies: &blocksOrDenies,
                        destTemple: &destTemple,
                        destGarden: &destGarden,
                        destCoastalTown: &destCoastalTown,
                        overallValue: &overallValue
                    )
                case .merchant:
                    let dests = reachableMerchantDestinations(from: me.merchantNodeID, steps: die.value, observation: observation, topology: topology)
                    var bestOverall: Float = -10.0
                    var bestDest: MerchantNodeID? = nil
                    for d in dests {
                        var cVP: Float = 0, cD: Float = 0, sD: Float = 0, wD: Float = 0, wQ: Float = 0, wS: Float = 0
                        var bD: Float = 0, dCT: Float = 0, dMT: Float = 0, ov: Float = 0
                        fillMerchantDestinationSignals(
                            dest: d,
                            observation: observation,
                            topology: topology,
                            commerceVP: &cVP,
                            coinDelta: &cD,
                            slabDelta: &sD,
                            wareDelta: &wD,
                            wareQuality: &wQ,
                            wareSynergy: &wS,
                            blocksOrDenies: &bD,
                            destCoastalTown: &dCT,
                            destMountainTown: &dMT,
                            overallValue: &ov
                        )
                        if ov > bestOverall {
                            bestOverall = ov
                            bestDest = d
                        }
                    }
                    if let bestDest {
                        fillMerchantDestinationSignals(
                            dest: bestDest,
                            observation: observation,
                            topology: topology,
                            commerceVP: &commerceVP,
                            coinDelta: &coinDelta,
                            slabDelta: &slabDelta,
                            wareDelta: &wareDelta,
                            wareQuality: &wareQuality,
                            wareSynergy: &wareSynergy,
                            blocksOrDenies: &blocksOrDenies,
                            destCoastalTown: &destCoastalTown,
                            destMountainTown: &destMountainTown,
                            overallValue: &overallValue
                        )
                    } else {
                        isProductive = 0.0
                        overallValue = -1.0
                    }
                case .artist:
                    let paths = reachableArtistPaths(from: me.artistRegionID, steps: die.value, topology: topology)
                    var bestOverall: Float = -10.0
                    var bestPath: [Int]? = nil
                    for path in paths {
                        var cVP: Float = 0, pF: Float = 0, pG: Float = 0, ov: Float = 0
                        fillArtistPathSignals(
                            path: path,
                            observation: observation,
                            topology: topology,
                            cultureVP: &cVP,
                            paintFlips: &pF,
                            paintGifts: &pG,
                            overallValue: &ov
                        )
                        if ov > bestOverall {
                            bestOverall = ov
                            bestPath = path
                        }
                    }
                    if let bestPath {
                        fillArtistPathSignals(
                            path: bestPath,
                            observation: observation,
                            topology: topology,
                            cultureVP: &cultureVP,
                            paintFlips: &paintFlips,
                            paintGifts: &paintGifts,
                            overallValue: &overallValue
                        )
                    } else {
                        isProductive = 0.0
                    }
                }
            }

        case .movePilgrim(let coastalNodeID):
            fillCoastalDestinationSignals(
                nodeID: coastalNodeID,
                observation: observation,
                topology: topology,
                faithVP: &faithVP,
                commerceVP: &commerceVP,
                coinDelta: &coinDelta,
                slabDelta: &slabDelta,
                claimsWave: &claimsWave,
                stealsWave: &stealsWave,
                claimsHotSpring: &claimsHotSpring,
                blocksOrDenies: &blocksOrDenies,
                destTemple: &destTemple,
                destGarden: &destGarden,
                destCoastalTown: &destCoastalTown,
                overallValue: &overallValue
            )

        case .moveMerchant(let path):
            if let dest = path.last {
                fillMerchantDestinationSignals(
                    dest: dest,
                    observation: observation,
                    topology: topology,
                    commerceVP: &commerceVP,
                    coinDelta: &coinDelta,
                    slabDelta: &slabDelta,
                    wareDelta: &wareDelta,
                    wareQuality: &wareQuality,
                    wareSynergy: &wareSynergy,
                    blocksOrDenies: &blocksOrDenies,
                    destCoastalTown: &destCoastalTown,
                    destMountainTown: &destMountainTown,
                    overallValue: &overallValue
                )
            }

        case .moveArtist(let path):
            fillArtistPathSignals(
                path: path,
                observation: observation,
                topology: topology,
                cultureVP: &cultureVP,
                paintFlips: &paintFlips,
                paintGifts: &paintGifts,
                overallValue: &overallValue
            )

        case .resolvePilgrimSpace:
            if case .awaitingSpaceAction(_, .pilgrimConfirm(let nodeID), _, _) = observation.phase {
                fillCoastalDestinationSignals(
                    nodeID: nodeID,
                    observation: observation,
                    topology: topology,
                    faithVP: &faithVP,
                    commerceVP: &commerceVP,
                    coinDelta: &coinDelta,
                    slabDelta: &slabDelta,
                    claimsWave: &claimsWave,
                    stealsWave: &stealsWave,
                    claimsHotSpring: &claimsHotSpring,
                    blocksOrDenies: &blocksOrDenies,
                    destTemple: &destTemple,
                    destGarden: &destGarden,
                    destCoastalTown: &destCoastalTown,
                    overallValue: &overallValue
                )
            }
            overallValue += 3.0

        case .skipSpaceAction:
            isProductive = 0.0
            overallValue = -4.0

        case .claimOrStealWaveTile(let kind):
            claimsWave = 1.0
            if let tile = observation.waveTiles.first(where: { $0.kind == kind }) {
                if tile.owner == .player(opp.color) {
                    stealsWave = 1.0
                    blocksOrDenies = 1.0
                }
                overallValue = 7.0 + (stealsWave > 0 ? 4.0 : 0.0)
                switch tile.power {
                case .tranquilPilgrim, .hastyPilgrim:
                    faithVP = 1.5
                case .craftyMerchant, .robustMerchant:
                    commerceVP = 2.0
                    overallValue += 1.5
                case .proficientArtist, .inspiredArtist:
                    cultureVP = 1.5
                }
            }

        case .discardOverflowWare(let ware):
            let price = Float(bestBoutiquePrice(for: ware, boutiques: observation.boutiques))
            wareDelta = -1.0
            wareQuality = -price
            // Prefer discarding low-value wares: higher overallValue when price is low
            overallValue = 4.0 - price

        case .drawMountainWares:
            let freeSlots = max(0, me.wareCapacity - me.wares.count)
            destMountainTown = 1.0
            if case .awaitingSpaceAction(_, .mountainTownConfirm(_, let drawCount), _, _) = observation.phase {
                let effective = min(freeSlots, min(drawCount, observation.wareBagRemainingCount))
                wareDelta = Float(effective)
                overallValue = Float(effective) * 2.5 + (effective > 0 ? 2.0 : -2.0)
                isProductive = effective > 0 ? 1.0 : 0.0
            } else {
                wareDelta = Float(min(freeSlots, 2))
                overallValue = freeSlots > 0 ? 4.0 : -2.0
            }

        case .keepDrawnWares(let indices):
            wareDelta = Float(indices.count)
            isProductive = indices.isEmpty ? 0.0 : 1.0
            if case .awaitingSpaceAction(_, .mountainTownKeepWares(_, let drawnOpt, _, _), _, _) = observation.phase,
               let drawn = drawnOpt {
                var totalPrice: Float = 0
                var synergy: Float = 0
                var keptCounts: [WareType: Int] = [:]
                for idx in indices where idx >= 0 && idx < drawn.count {
                    let w = drawn[idx]
                    let price = Float(bestBoutiquePrice(for: w, boutiques: observation.boutiques))
                    totalPrice += price
                    let existing = me.wares.filter { $0 == w }.count + (keptCounts[w] ?? 0)
                    synergy += Float(existing) * 0.5
                    keptCounts[w, default: 0] += 1
                }
                wareQuality = indices.isEmpty ? 0.0 : totalPrice / Float(indices.count)
                wareSynergy = synergy
                overallValue = totalPrice * 1.1 + synergy * 0.8 + Float(indices.count) * 0.8
            } else {
                overallValue = Float(indices.count) * 2.0
            }

        case .sellWares(let quantity):
            destCoastalTown = 1.0
            wareDelta = -Float(quantity)
            if case .awaitingSpaceAction(_, .coastalTownSellWares(_, _, let price, _), _, _) = observation.phase {
                let earned = quantity * price
                coinDelta = Float(earned)
                let newSlabs = expectedSlabsGained(currentCoins: me.coins, coinsAdded: earned, currentSlabs: me.goldSlabs, bankRemaining: observation.bankGoldSlabsRemaining)
                slabDelta = Float(newSlabs)
                let vpGain = commercePoints(forSlabs: me.goldSlabs + newSlabs) - me.score.commerce
                commerceVP = Float(vpGain)
                wareQuality = Float(price)
                overallValue = Float(earned) * 1.5 + Float(vpGain) * 2.5
            } else {
                overallValue = Float(quantity) * 4.0
            }

        case .artistPaint:
            if case .awaitingSpaceAction(_, .artistActionChoice(_, _, let flipCount), _, _) = observation.phase {
                let flips = min(me.faceDownCount, flipCount)
                paintFlips = Float(flips)
                overallValue = Float(flips) * 2.8 + (me.faceUpCount == 0 && flips > 0 ? 3.5 : 0.0)
                isProductive = flips > 0 ? 1.0 : 0.0
            } else {
                paintFlips = 1.0
                overallValue = 3.0
            }

        case .artistGift(let count):
            paintGifts = Float(count)
            let vpGain = culturePoints(forGiftedCount: me.giftedCount + count) - me.score.culture
            cultureVP = Float(vpGain)
            overallValue = Float(vpGain) * 3.0 + Float(count) * 3.5

        case .spendHotSpring:
            spendsHotSpring = 1.0
            if case .awaitingHotSpringDecision(_, let lastDie) = observation.phase {
                let repeatAction = GameAction.selectDie(lastDie.character)
                let sub = encode(action: repeatAction, observation: observation, topology: topology)
                faithVP = sub[19] * 10.0
                commerceVP = sub[20] * 12.0
                cultureVP = sub[21] * 10.0
                overallValue = max(2.0, sub[39] * 20.0)
            } else {
                overallValue = 5.0
            }

        case .declineHotSpring:
            isProductive = 0.5
            overallValue = 2.0
        }

        f[19] = clamp(faithVP / 10.0, -2.0, 3.0)
        f[20] = clamp(commerceVP / 12.0, -2.0, 3.0)
        f[21] = clamp(cultureVP / 10.0, -2.0, 3.0)
        f[22] = clamp(coinDelta / 10.0, -2.0, 3.0)
        f[23] = clamp(slabDelta / 2.0, -1.0, 3.0)
        f[24] = clamp(wareDelta / 4.0, -2.0, 2.0)
        f[25] = clamp(wareQuality / 4.0, -2.0, 2.0)
        f[26] = clamp(wareSynergy / 3.0, 0.0, 2.0)
        f[27] = clamp(paintFlips / 4.0, 0.0, 2.0)
        f[28] = clamp(paintGifts / 3.0, 0.0, 2.0)
        f[29] = claimsWave
        f[30] = stealsWave
        f[31] = claimsHotSpring
        f[32] = spendsHotSpring
        f[33] = blocksOrDenies
        f[34] = destTemple
        f[35] = destGarden
        f[36] = destCoastalTown
        f[37] = destMountainTown
        f[38] = isProductive
        f[39] = clamp(overallValue / 20.0, -2.0, 3.0)

        return f
    }

    // MARK: - Internal Helpers (Strictly Public Observation Only)

    private static func actionKindIndex(_ action: GameAction) -> Int {
        switch action {
        case .rollDice: return 0
        case .selectDie: return 1
        case .movePilgrim: return 2
        case .moveMerchant: return 3
        case .moveArtist: return 4
        case .resolvePilgrimSpace: return 5
        case .skipSpaceAction: return 6
        case .claimOrStealWaveTile: return 7
        case .discardOverflowWare: return 8
        case .drawMountainWares: return 9
        case .keepDrawnWares: return 10
        case .sellWares: return 11
        case .artistPaint: return 12
        case .artistGift: return 13
        case .spendHotSpring: return 14
        case .declineHotSpring: return 15
        }
    }

    private static func characterAffinity(of action: GameAction, observation: PlayerObservation) -> CharacterType? {
        switch action {
        case .selectDie(let ch):
            return ch
        case .movePilgrim, .resolvePilgrimSpace, .claimOrStealWaveTile:
            return .pilgrim
        case .moveMerchant, .discardOverflowWare, .drawMountainWares, .keepDrawnWares, .sellWares:
            return .merchant
        case .moveArtist, .artistPaint, .artistGift:
            return .artist
        case .spendHotSpring, .declineHotSpring:
            if case .awaitingHotSpringDecision(_, let lastDie) = observation.phase {
                return lastDie.character
            }
            return nil
        case .skipSpaceAction:
            if case .awaitingSpaceAction(_, _, let die, _) = observation.phase {
                return die.character
            }
            return nil
        case .rollDice:
            return nil
        }
    }

    private static func fillCoastalDestinationSignals(
        nodeID: Int,
        observation: PlayerObservation,
        topology: BoardTopology,
        faithVP: inout Float,
        commerceVP: inout Float,
        coinDelta: inout Float,
        slabDelta: inout Float,
        claimsWave: inout Float,
        stealsWave: inout Float,
        claimsHotSpring: inout Float,
        blocksOrDenies: inout Float,
        destTemple: inout Float,
        destGarden: inout Float,
        destCoastalTown: inout Float,
        overallValue: inout Float
    ) {
        let me = observation.selfState
        let opp = observation.opponentState
        let node = topology.coastalNode(nodeID)

        switch node.kind {
        case .temple:
            destTemple = 1.0
            if me.templeTrack < BoardTopology.templeMax {
                let gain = Float((me.templeTrack + 1) * me.gardenTrack - me.score.faith)
                faithVP = gain
                overallValue = gain * 2.2 + 2.5
            }
        case .garden:
            destGarden = 1.0
            if me.gardenTrack < BoardTopology.gardenMax {
                let gain = Float(me.templeTrack * (me.gardenTrack + 1) - me.score.faith)
                faithVP = gain
                overallValue = gain * 2.2 + 2.5
            }
        case .coastalTown(let townIndex):
            destCoastalTown = 1.0
            let coins = townIndex < observation.boutiques.count ? observation.boutiques[townIndex].value : 2
            coinDelta = Float(coins)
            let newSlabs = expectedSlabsGained(currentCoins: me.coins, coinsAdded: coins, currentSlabs: me.goldSlabs, bankRemaining: observation.bankGoldSlabsRemaining)
            slabDelta = Float(newSlabs)
            let vpGain = commercePoints(forSlabs: me.goldSlabs + newSlabs) - me.score.commerce
            commerceVP = Float(vpGain)
            // Blocking signal if opponent holds wares matching this boutique
            if townIndex < observation.boutiques.count {
                let w = observation.boutiques[townIndex].ware
                if opp.wares.contains(w) {
                    blocksOrDenies = 1.0
                }
            }
            overallValue = Float(coins) * 1.4 + Float(vpGain) * 2.2 + blocksOrDenies * 1.5
        case .hotSpring:
            if observation.hotSpringOwner != .player(me.color) {
                claimsHotSpring = 1.0
                if observation.hotSpringOwner == .player(opp.color) {
                    blocksOrDenies = 1.0
                }
                overallValue = 8.0 + blocksOrDenies * 2.0
            } else {
                overallValue = 1.0
            }
        case .seashore:
            if !observation.waveTiles.isEmpty {
                let unownedOrOpp = observation.waveTiles.filter { $0.owner != .player(me.color) }
                if !unownedOrOpp.isEmpty {
                    claimsWave = 1.0
                    if unownedOrOpp.contains(where: { $0.owner == .player(opp.color) }) {
                        stealsWave = 1.0
                        blocksOrDenies = 1.0
                    }
                    overallValue = 7.5 + stealsWave * 2.5
                }
            }
        }
    }

    private static func fillMerchantDestinationSignals(
        dest: MerchantNodeID,
        observation: PlayerObservation,
        topology: BoardTopology,
        commerceVP: inout Float,
        coinDelta: inout Float,
        slabDelta: inout Float,
        wareDelta: inout Float,
        wareQuality: inout Float,
        wareSynergy: inout Float,
        blocksOrDenies: inout Float,
        destCoastalTown: inout Float,
        destMountainTown: inout Float,
        overallValue: inout Float
    ) {
        let me = observation.selfState
        let opp = observation.opponentState

        switch dest {
        case .coastalTown(let townIndex):
            destCoastalTown = 1.0
            guard townIndex < observation.boutiques.count else { return }
            let boutique = observation.boutiques[townIndex]
            let count = me.wares.filter { $0 == boutique.ware }.count
            if opp.wares.contains(boutique.ware) {
                blocksOrDenies = 1.0
            }
            if count > 0 {
                let bonus = hasPower(.craftyMerchant, owner: me.color, in: observation) ? 1 : 0
                let price = boutique.value + bonus
                let earned = count * price
                coinDelta = Float(earned)
                let newSlabs = expectedSlabsGained(currentCoins: me.coins, coinsAdded: earned, currentSlabs: me.goldSlabs, bankRemaining: observation.bankGoldSlabsRemaining)
                slabDelta = Float(newSlabs)
                let vpGain = commercePoints(forSlabs: me.goldSlabs + newSlabs) - me.score.commerce
                commerceVP = Float(vpGain)
                wareDelta = -Float(count)
                wareQuality = Float(price)
                overallValue = Float(earned) * 1.7 + Float(vpGain) * 2.5
            } else {
                overallValue = 0.5 + blocksOrDenies * 1.0
            }

        case .mountainTown(let mtID):
            destMountainTown = 1.0
            let freeSlots = max(0, me.wareCapacity - me.wares.count)
            if freeSlots > 0 && observation.wareBagRemainingCount > 0 {
                let drawVal = topology.mountainTown(mtID).drawValue + (hasPower(.robustMerchant, owner: me.color, in: observation) ? 1 : 0)
                let effective = min(freeSlots, min(drawVal, observation.wareBagRemainingCount))
                wareDelta = Float(effective)
                wareQuality = expectedBagWarePrice(observation: observation)
                wareSynergy = Float(drawVal) * 0.4
                overallValue = Float(effective) * 3.0 + Float(drawVal) * 0.6
            } else {
                overallValue = 0.2
            }
        }
    }

    private static func fillArtistPathSignals(
        path: [Int],
        observation: PlayerObservation,
        topology: BoardTopology,
        cultureVP: inout Float,
        paintFlips: inout Float,
        paintGifts: inout Float,
        overallValue: inout Float
    ) {
        guard let dest = path.last else { return }
        let me = observation.selfState
        let inspired = hasPower(.inspiredArtist, owner: me.color, in: observation)
        let giftCount = maxPublicGiftCount(path: path, destination: dest, me: me, inspired: inspired, topology: topology)
        let giftVP = giftCount > 0 ? Float(culturePoints(forGiftedCount: me.giftedCount + giftCount) - me.score.culture) : 0.0
        let giftScore = giftVP * 3.0 + Float(giftCount) * 3.5

        var flips = 0
        if me.faceDownCount > 0 {
            let meeples = countMeeplesInOrBordering(regionID: dest, observation: observation, topology: topology)
            let bonus = hasPower(.proficientArtist, owner: me.color, in: observation) ? 1 : 0
            flips = min(me.faceDownCount, meeples + bonus)
        }
        let paintScore = Float(flips) * 2.5 + (me.faceUpCount == 0 && flips > 0 ? 3.5 : 0.0)

        paintGifts = Float(giftCount)
        paintFlips = Float(flips)
        cultureVP = giftVP
        overallValue = max(giftScore, paintScore)
    }

    private static func predictedPilgrimDestination(
        dieValue: Int,
        observation: PlayerObservation,
        topology: BoardTopology
    ) -> Int {
        let me = observation.selfState
        let count = topology.coastalNodes.count
        var steps = dieValue
        if hasPower(.tranquilPilgrim, owner: me.color, in: observation) {
            steps = max(1, steps - 1)
        } else if hasPower(.hastyPilgrim, owner: me.color, in: observation) {
            steps += 1
        }
        var current = (me.pilgrimNodeID + steps) % count
        for _ in 0..<count {
            if !isCoastalOccupied(current, observation: observation, topology: topology) {
                break
            }
            current = (current + 1) % count
        }
        return current
    }

    private static func reachableMerchantDestinations(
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

    private static func reachableArtistPaths(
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

    private static func maxPublicGiftCount(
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

    private static func countMeeplesInOrBordering(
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

    private static func isCoastalOccupied(_ coastalNodeID: Int, observation: PlayerObservation, topology: BoardTopology) -> Bool {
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

    private static func isCoastalTownOccupied(_ townIndex: Int, observation: PlayerObservation, topology: BoardTopology) -> Bool {
        isCoastalOccupied(topology.coastalNodeID(forCoastalTown: townIndex), observation: observation, topology: topology)
    }

    private static func hasPower(_ power: WaveTilePower, owner: PlayerColor, in observation: PlayerObservation) -> Bool {
        observation.waveTiles.contains { $0.owner == .player(owner) && $0.power == power }
    }

    private static func bestBoutiquePrice(for ware: WareType, boutiques: [BoutiqueToken]) -> Int {
        boutiques.filter { $0.ware == ware }.map(\.value).max() ?? 2
    }

    private static func expectedBagWarePrice(observation: PlayerObservation) -> Float {
        let total = observation.wareBagCounts.total
        guard total > 0 else { return 2.0 }
        var weightedSum: Float = 0
        for ware in WareType.allCases {
            let c = observation.wareBagCounts.count(for: ware)
            if c > 0 {
                weightedSum += Float(c * bestBoutiquePrice(for: ware, boutiques: observation.boutiques))
            }
        }
        return weightedSum / Float(total)
    }

    private static func expectedSlabsGained(
        currentCoins: Int,
        coinsAdded: Int,
        currentSlabs: Int,
        bankRemaining: Int
    ) -> Int {
        let possible = (currentCoins + coinsAdded) / BoardTopology.coinsPerGoldSlab
        let maxRoom = max(0, BoardTopology.goldSlabPoints.count - currentSlabs)
        return min(possible, min(maxRoom, bankRemaining))
    }

    private static func commercePoints(forSlabs slabs: Int) -> Int {
        guard slabs > 0 else { return 0 }
        let idx = min(slabs, BoardTopology.goldSlabPoints.count) - 1
        return BoardTopology.goldSlabPoints[idx]
    }

    private static func culturePoints(forGiftedCount count: Int) -> Int {
        guard count > 0 else { return 0 }
        let idx = min(count, BoardTopology.artistSlotPoints.count) - 1
        return BoardTopology.artistSlotPoints[idx]
    }

    private static func clamp(_ x: Float, _ lo: Float, _ hi: Float) -> Float {
        min(max(x, lo), hi)
    }
}
