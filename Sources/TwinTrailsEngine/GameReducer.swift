import Foundation

public enum GameAction: Codable, Equatable, Hashable, Sendable {
    case rollDice
    case selectDie(CharacterType)
    case movePilgrim(coastalNodeID: Int)
    case moveMerchant(path: [MerchantNodeID])
    case moveArtist(path: [Int])
    case resolvePilgrimSpace
    case skipSpaceAction
    case claimOrStealWaveTile(WaveTileKind)
    case discardOverflowWare(WareType)
    case drawMountainWares
    case keepDrawnWares(indices: [Int])
    case sellWares(quantity: Int)
    case artistPaint
    case artistGift(count: Int)
    case spendHotSpring
    case declineHotSpring
}

public enum GameRuleError: Error, Equatable, LocalizedError, Sendable {
    case invalidActionForPhase(String)
    case dieAlreadyUsed(CharacterType)
    case illegalMovement(String)
    case illegalSpaceAction(String)

    public var errorDescription: String? {
        switch self {
        case .invalidActionForPhase(let msg): return msg
        case .dieAlreadyUsed(let ch): return "\(ch.displayName) die has already been used this turn."
        case .illegalMovement(let msg): return msg
        case .illegalSpaceAction(let msg): return msg
        }
    }
}

public enum LegalActionGenerator {
    public static func legalActions(in state: GameState) -> [GameAction] {
        switch state.phase {
        case .awaitingRoll:
            return [.rollDice]

        case .awaitingDieSelection:
            return state.dice.filter { !$0.isUsed }.map { .selectDie($0.character) }

        case .awaitingDestination(let actor, let die, _):
            switch die.character {
            case .pilgrim:
                let move = MovementCalculator.pilgrimMove(for: actor, dieValue: die.value, in: state)
                return [.movePilgrim(coastalNodeID: move.destination)]
            case .merchant:
                let paths = MovementCalculator.merchantPaths(for: actor, dieValue: die.value, in: state)
                return paths.map { .moveMerchant(path: $0) }
            case .artist:
                let paths = MovementCalculator.artistPaths(for: actor, dieValue: die.value, in: state)
                return paths.map { .moveArtist(path: $0) }
            }

        case .awaitingSpaceAction(let actor, let pending, _, _):
            switch pending {
            case .pilgrimConfirm:
                return [.resolvePilgrimSpace, .skipSpaceAction]

            case .seashoreWaveChoice(let kinds):
                return kinds.map { .claimOrStealWaveTile($0) } + [.skipSpaceAction]

            case .robustMerchantOverflowDiscard(let affected, _, _, _):
                let uniqueWares = WareType.allCases.filter { state.player(affected).wares.contains($0) }
                return uniqueWares.map { .discardOverflowWare($0) }

            case .mountainTownConfirm:
                return [.drawMountainWares, .skipSpaceAction]

            case .mountainTownKeepWares(_, let drawn, let maxKeep):
                var actions: [GameAction] = []
                let combos = indexCombinations(count: drawn.count, maxSize: min(maxKeep, drawn.count))
                for indices in combos {
                    actions.append(.keepDrawnWares(indices: indices))
                }
                return actions

            case .coastalTownSellWares(_, _, _, let maxQty):
                var actions: [GameAction] = [.skipSpaceAction]
                if maxQty > 0 {
                    for q in 1...maxQty {
                        actions.append(.sellWares(quantity: q))
                    }
                }
                return actions

            case .artistActionChoice(_, let visitedPath, let paintFlipCount):
                var actions: [GameAction] = []
                if paintFlipCount > 0 {
                    actions.append(.artistPaint)
                }
                let maxGifts = MovementCalculator.maxArtistGiftCount(for: actor, visitedPath: visitedPath, state: state)
                if maxGifts > 0 {
                    for c in 1...maxGifts {
                        actions.append(.artistGift(count: c))
                    }
                }
                actions.append(.skipSpaceAction)
                return actions
            }

        case .awaitingHotSpringDecision:
            return [.spendHotSpring, .declineHotSpring]

        case .gameOver:
            return []
        }
    }

    private static func indexCombinations(count: Int, maxSize: Int) -> [[Int]] {
        var result: [[Int]] = [[]]
        guard count > 0, maxSize > 0 else { return result }

        func backtrack(start: Int, current: [Int]) {
            if current.count == maxSize { return }
            for i in start..<count {
                let next = current + [i]
                result.append(next)
                backtrack(start: i + 1, current: next)
            }
        }
        backtrack(start: 0, current: [])
        return result
    }
}

public enum GameReducer {
    public static func apply(_ action: GameAction, to state: GameState) throws -> GameState {
        var next = state
        try applyInPlace(action, to: &next)
        return next
    }

    private static func applyInPlace(_ action: GameAction, to state: inout GameState) throws {
        switch (state.phase, action) {
        case (.awaitingRoll(let active), .rollDice):
            handleRollDice(active: active, state: &state)

        case (.awaitingDieSelection(let acting, _), .selectDie(let character)):
            try handleSelectDie(acting: acting, character: character, state: &state)

        case (.awaitingDestination(let acting, let die, let isHotSpringRepeat), .movePilgrim(let coastalNodeID)):
            try handleMovePilgrim(acting: acting, die: die, targetNodeID: coastalNodeID, isHotSpringRepeat: isHotSpringRepeat, state: &state)

        case (.awaitingDestination(let acting, let die, let isHotSpringRepeat), .moveMerchant(let path)):
            try handleMoveMerchant(acting: acting, die: die, path: path, isHotSpringRepeat: isHotSpringRepeat, state: &state)

        case (.awaitingDestination(let acting, let die, let isHotSpringRepeat), .moveArtist(let path)):
            try handleMoveArtist(acting: acting, die: die, path: path, isHotSpringRepeat: isHotSpringRepeat, state: &state)

        case (.awaitingSpaceAction(let acting, let pending, let die, let isHotSpringRepeat), _):
            try handleSpaceAction(acting: acting, pending: pending, die: die, isHotSpringRepeat: isHotSpringRepeat, action: action, state: &state)

        case (.awaitingHotSpringDecision(let acting, let lastDie), .spendHotSpring):
            handleSpendHotSpring(acting: acting, lastDie: lastDie, state: &state)

        case (.awaitingHotSpringDecision(let acting, _), .declineHotSpring):
            state.appendLog(actor: acting, summary: "Saved Hot Spring token for a future turn.")
            advanceTurnAfterPick(state: &state)

        default:
            throw GameRuleError.invalidActionForPhase("Action \(action) is not valid in phase \(state.phase).")
        }
    }

    // MARK: - Roll & Die Selection

    private static func handleRollDice(active: PlayerColor, state: inout GameState) {
        if case .player(let holder) = state.hotSpringOwner {
            state.hotSpringEligiblePlayerThisTurn = holder
        } else {
            state.hotSpringEligiblePlayerThisTurn = nil
        }

        state.dice = CharacterType.allCases.map { character in
            let face = CharacterDie.faces.randomElement(using: &state.rng) ?? 1
            return CharacterDie(character: character, value: face, isUsed: false)
        }
        state.currentPickIndex = 0
        state.phase = .awaitingDieSelection(actingPlayer: active, pickIndex: 0)

        let rollText = state.dice.map { "\($0.character.displayName) \($0.value)" }.joined(separator: ", ")
        state.appendLog(actor: active, summary: "Rolled dice: \(rollText).")
    }

    private static func handleSelectDie(acting: PlayerColor, character: CharacterType, state: inout GameState) throws {
        guard let idx = state.dice.firstIndex(where: { $0.character == character }) else {
            throw GameRuleError.invalidActionForPhase("Missing die for \(character).")
        }
        guard !state.dice[idx].isUsed else {
            throw GameRuleError.dieAlreadyUsed(character)
        }

        state.dice[idx].isUsed = true
        let die = state.dice[idx]
        state.appendLog(actor: acting, character: character, summary: "Drafted \(character.displayName) die (\(die.value)).")

        enterDestinationOrBlocked(acting: acting, die: die, isHotSpringRepeat: false, state: &state)
    }

    private static func enterDestinationOrBlocked(
        acting: PlayerColor,
        die: CharacterDie,
        isHotSpringRepeat: Bool,
        state: inout GameState
    ) {
        if die.character == .merchant {
            let paths = MovementCalculator.merchantPaths(for: acting, dieValue: die.value, in: state)
            if paths.isEmpty {
                state.appendLog(actor: acting, character: .merchant, summary: "Merchant has no legal move of \(die.value) and stays in place.")
                finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)
                return
            }
        }
        state.phase = .awaitingDestination(actingPlayer: acting, die: die, isHotSpringRepeat: isHotSpringRepeat)
    }

    // MARK: - Character Movement

    private static func handleMovePilgrim(
        acting: PlayerColor,
        die: CharacterDie,
        targetNodeID: Int,
        isHotSpringRepeat: Bool,
        state: inout GameState
    ) throws {
        guard die.character == .pilgrim else {
            throw GameRuleError.illegalMovement("Selected die is not the Pilgrim die.")
        }
        let move = MovementCalculator.pilgrimMove(for: acting, dieValue: die.value, in: state)
        guard move.destination == targetNodeID else {
            throw GameRuleError.illegalMovement("Pilgrim must move to coastal node \(move.destination), not \(targetNodeID).")
        }

        state.updatePlayer(acting) { $0.pilgrimNodeID = targetNodeID }
        let node = state.topology.coastalNode(targetNodeID)
        let skipNote = move.skippedOccupiedSpaces > 0 ? " (skipped \(move.skippedOccupiedSpaces) occupied)" : ""
        state.appendLog(actor: acting, character: .pilgrim, summary: "Moved Pilgrim to \(node.name)\(skipNote).")

        switch node.kind {
        case .temple, .garden, .coastalTown, .hotSpring:
            state.phase = .awaitingSpaceAction(
                actingPlayer: acting,
                pending: .pilgrimConfirm(coastalNodeID: targetNodeID),
                die: die,
                isHotSpringRepeat: isHotSpringRepeat
            )
        case .seashore:
            if state.waveTiles.isEmpty {
                state.appendLog(actor: acting, character: .pilgrim, summary: "Wave tiles are disabled; Seashore has no effect.")
                finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)
                return
            }
            let unclaimed = state.waveTiles.filter { $0.owner == .board }.map(\.kind)
            let choices: [WaveTileKind]
            if !unclaimed.isEmpty {
                choices = unclaimed
            } else {
                choices = state.waveTiles.filter { $0.owner == .player(acting.opponent) }.map(\.kind)
            }
            if choices.isEmpty {
                state.appendLog(actor: acting, character: .pilgrim, summary: "Already holds all 3 Wave tiles; Seashore has no effect.")
                finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)
                return
            }
            state.phase = .awaitingSpaceAction(
                actingPlayer: acting,
                pending: .seashoreWaveChoice(availableKinds: choices),
                die: die,
                isHotSpringRepeat: isHotSpringRepeat
            )
        }
    }

    private static func handleMoveMerchant(
        acting: PlayerColor,
        die: CharacterDie,
        path: [MerchantNodeID],
        isHotSpringRepeat: Bool,
        state: inout GameState
    ) throws {
        guard die.character == .merchant else {
            throw GameRuleError.illegalMovement("Selected die is not the Merchant die.")
        }
        let legalPaths = MovementCalculator.merchantPaths(for: acting, dieValue: die.value, in: state)
        guard legalPaths.contains(path), let destination = path.last else {
            throw GameRuleError.illegalMovement("Merchant path \(path) is not legal.")
        }

        state.updatePlayer(acting) { $0.merchantNodeID = destination }
        let destName = state.topology.name(of: destination)
        state.appendLog(actor: acting, character: .merchant, summary: "Moved Merchant to \(destName).")

        switch destination {
        case .mountainTown(let mtID):
            let town = state.topology.mountainTown(mtID)
            let bonus = state.hasWavePower(.robustMerchant, for: acting) ? 1 : 0
            let drawCount = min(town.drawValue + bonus, state.wareBag.count)
            if drawCount == 0 {
                state.appendLog(actor: acting, character: .merchant, summary: "Ware bag is empty; no Wares to draw.")
                finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)
                return
            }
            state.phase = .awaitingSpaceAction(
                actingPlayer: acting,
                pending: .mountainTownConfirm(mountainTownID: mtID, drawCount: drawCount),
                die: die,
                isHotSpringRepeat: isHotSpringRepeat
            )

        case .coastalTown(let townIndex):
            let boutique = state.boutiques[townIndex]
            let matchingCount = state.player(acting).wares.filter { $0 == boutique.ware }.count
            if matchingCount == 0 {
                state.appendLog(actor: acting, character: .merchant, summary: "No matching \(boutique.ware.displayName) Wares to sell at \(destName).")
                finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)
                return
            }
            let bonus = state.hasWavePower(.craftyMerchant, for: acting) ? 1 : 0
            state.phase = .awaitingSpaceAction(
                actingPlayer: acting,
                pending: .coastalTownSellWares(
                    townIndex: townIndex,
                    wareType: boutique.ware,
                    pricePerWare: boutique.value + bonus,
                    maxQuantity: matchingCount
                ),
                die: die,
                isHotSpringRepeat: isHotSpringRepeat
            )
        }
    }

    private static func handleMoveArtist(
        acting: PlayerColor,
        die: CharacterDie,
        path: [Int],
        isHotSpringRepeat: Bool,
        state: inout GameState
    ) throws {
        guard die.character == .artist else {
            throw GameRuleError.illegalMovement("Selected die is not the Artist die.")
        }
        let legalPaths = MovementCalculator.artistPaths(for: acting, dieValue: die.value, in: state)
        guard legalPaths.contains(path), let destination = path.last else {
            throw GameRuleError.illegalMovement("Artist path \(path) is not legal.")
        }

        state.updatePlayer(acting) { $0.artistRegionID = destination }
        let region = state.topology.region(destination)
        state.appendLog(actor: acting, character: .artist, summary: "Moved Artist to \(region.name) (\(region.landscape.displayName)).")

        let paintCount = MovementCalculator.artistPaintFlipCount(for: acting, inRegion: destination, state: state)
        let maxGifts = MovementCalculator.maxArtistGiftCount(for: acting, visitedPath: path, state: state)

        if paintCount == 0 && maxGifts == 0 {
            state.appendLog(actor: acting, character: .artist, summary: "No Paint flips or matching Gift available.")
            finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)
            return
        }

        state.phase = .awaitingSpaceAction(
            actingPlayer: acting,
            pending: .artistActionChoice(regionID: destination, visitedPath: path, paintFlipCount: paintCount),
            die: die,
            isHotSpringRepeat: isHotSpringRepeat
        )
    }

    // MARK: - Space Actions

    private static func handleSpaceAction(
        acting: PlayerColor,
        pending: PendingSpaceAction,
        die: CharacterDie,
        isHotSpringRepeat: Bool,
        action: GameAction,
        state: inout GameState
    ) throws {
        switch (pending, action) {
        case (.pilgrimConfirm, .skipSpaceAction),
             (.seashoreWaveChoice, .skipSpaceAction),
             (.mountainTownConfirm, .skipSpaceAction),
             (.coastalTownSellWares, .skipSpaceAction),
             (.artistActionChoice, .skipSpaceAction):
            state.appendLog(actor: acting, character: die.character, summary: "Skipped landing space effect.")
            finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)

        case (.pilgrimConfirm(let coastalNodeID), .resolvePilgrimSpace):
            let node = state.topology.coastalNode(coastalNodeID)
            switch node.kind {
            case .temple:
                let prev = state.player(acting).templeTrack
                let updated = min(BoardTopology.templeMax, prev + 1)
                state.updatePlayer(acting) { $0.templeTrack = updated }
                state.appendLog(actor: acting, character: .pilgrim, summary: "Advanced Temple track to \(updated).")
                checkEndgameTriggers(state: &state)

            case .garden:
                let prev = state.player(acting).gardenTrack
                let updated = min(BoardTopology.gardenMax, prev + 1)
                state.updatePlayer(acting) { $0.gardenTrack = updated }
                state.appendLog(actor: acting, character: .pilgrim, summary: "Advanced Garden track to \(updated).")
                checkEndgameTriggers(state: &state)

            case .coastalTown(let townIndex):
                let gain = state.boutiques[townIndex].value
                addCoins(gain, to: acting, character: .pilgrim, state: &state)

            case .hotSpring:
                // If stolen from opponent, opponent can no longer spend it this turn; thief also cannot spend on acquisition turn.
                state.hotSpringOwner = .player(acting)
                if state.hotSpringEligiblePlayerThisTurn != acting {
                    state.hotSpringEligiblePlayerThisTurn = nil
                }
                state.appendLog(actor: acting, character: .pilgrim, summary: "Claimed the Hot Spring token.")

            case .seashore:
                throw GameRuleError.illegalSpaceAction("Seashore must be resolved via claimOrStealWaveTile.")
            }
            finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)

        case (.seashoreWaveChoice(let availableKinds), .claimOrStealWaveTile(let kind)):
            guard availableKinds.contains(kind),
                  let tileIdx = state.waveTiles.firstIndex(where: { $0.kind == kind }) else {
                throw GameRuleError.illegalSpaceAction("Wave tile \(kind) is not available to claim or steal.")
            }
            let previousOwner = state.waveTiles[tileIdx].owner
            let power = state.waveTiles[tileIdx].power
            state.waveTiles[tileIdx].owner = .player(acting)

            let verb = previousOwner == .board ? "Claimed" : "Stole"
            state.appendLog(actor: acting, character: .pilgrim, summary: "\(verb) \(power.title) Wave tile.")

            // Check if Robust Merchant was stolen while victim holds 6 Wares!
            if power == .robustMerchant,
               case .player(let victim) = previousOwner,
               victim != acting,
               state.player(victim).wares.count > BoardTopology.standardWareCapacity {
                state.phase = .awaitingSpaceAction(
                    actingPlayer: victim,
                    pending: .robustMerchantOverflowDiscard(
                        affectedPlayer: victim,
                        resumeActor: acting,
                        resumeDie: die,
                        resumeWasHotSpring: isHotSpringRepeat
                    ),
                    die: die,
                    isHotSpringRepeat: isHotSpringRepeat
                )
                return
            }

            finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)

        case (.robustMerchantOverflowDiscard(let affected, let resumeActor, let resumeDie, let resumeWasHotSpring), .discardOverflowWare(let ware)):
            guard acting == affected,
                  let idx = state.player(affected).wares.firstIndex(of: ware) else {
                throw GameRuleError.illegalSpaceAction("Player does not hold \(ware.displayName) to return.")
            }
            state.updatePlayer(affected) {
                $0.wares.remove(at: idx)
                $0.wares.sort()
            }
            state.wareBag.append(ware)
            state.wareBag.shuffle(using: &state.rng)
            state.appendLog(actor: affected, character: .merchant, summary: "Returned 1 \(ware.displayName) to the bag after losing Robust Merchant.")
            finishActionOrOfferHotSpring(actor: resumeActor, die: resumeDie, wasHotSpringRepeat: resumeWasHotSpring, state: &state)

        case (.mountainTownConfirm(let mtID, let drawCount), .drawMountainWares):
            var drawn: [WareType] = []
            state.wareBag.shuffle(using: &state.rng)
            let actual = min(drawCount, state.wareBag.count)
            for _ in 0..<actual {
                drawn.append(state.wareBag.removeLast())
            }
            drawn.sort()
            let capacity = state.wareCapacity(for: acting)
            let maxKeep = max(0, capacity - state.player(acting).wares.count)
            state.appendLog(
                actor: acting,
                character: .merchant,
                summary: "Drew \(drawn.map(\.displayName).joined(separator: ", ")) from the Ware bag."
            )
            state.phase = .awaitingSpaceAction(
                actingPlayer: acting,
                pending: .mountainTownKeepWares(mountainTownID: mtID, drawnWares: drawn, maxKeep: maxKeep),
                die: die,
                isHotSpringRepeat: isHotSpringRepeat
            )

        case (.mountainTownKeepWares(_, let drawn, let maxKeep), .keepDrawnWares(let indices)):
            let uniqueSorted = Array(Set(indices)).sorted()
            guard uniqueSorted.count == indices.count,
                  uniqueSorted.count <= maxKeep,
                  uniqueSorted.allSatisfy({ $0 >= 0 && $0 < drawn.count }) else {
                throw GameRuleError.illegalSpaceAction("Invalid kept Ware selection.")
            }
            let keepSet = Set(uniqueSorted)
            var kept: [WareType] = []
            var returned: [WareType] = []
            for (idx, ware) in drawn.enumerated() {
                if keepSet.contains(idx) {
                    kept.append(ware)
                } else {
                    returned.append(ware)
                }
            }
            state.updatePlayer(acting) {
                $0.wares.append(contentsOf: kept)
                $0.wares.sort()
            }
            state.wareBag.append(contentsOf: returned)
            state.wareBag.shuffle(using: &state.rng)

            let keptDesc = kept.isEmpty ? "no Wares" : kept.map(\.displayName).joined(separator: ", ")
            state.appendLog(actor: acting, character: .merchant, summary: "Kept \(keptDesc) (returned \(returned.count) to bag).")
            finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)

        case (.coastalTownSellWares(_, let wareType, let pricePerWare, let maxQuantity), .sellWares(let quantity)):
            guard quantity >= 1 && quantity <= maxQuantity else {
                throw GameRuleError.illegalSpaceAction("Sell quantity \(quantity) must be between 1 and \(maxQuantity).")
            }
            var removed = 0
            state.updatePlayer(acting) { player in
                player.wares.removeAll { ware in
                    if ware == wareType && removed < quantity {
                        removed += 1
                        return true
                    }
                    return false
                }
                player.wares.sort()
            }
            state.wareBag.append(contentsOf: Array(repeating: wareType, count: quantity))
            state.wareBag.shuffle(using: &state.rng)
            let coinsEarned = quantity * pricePerWare
            state.appendLog(actor: acting, character: .merchant, summary: "Sold \(quantity) \(wareType.displayName) for \(coinsEarned) coins.")
            addCoins(coinsEarned, to: acting, character: .merchant, state: &state, logCoinGain: false)
            finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)

        case (.artistActionChoice(_, _, let paintFlipCount), .artistPaint):
            guard paintFlipCount > 0 else {
                throw GameRuleError.illegalSpaceAction("No Painting tiles available to flip.")
            }
            var flipped = 0
            state.updatePlayer(acting) { player in
                for i in player.paintingTiles.indices where player.paintingTiles[i].state == .faceDown && flipped < paintFlipCount {
                    player.paintingTiles[i].state = .faceUp
                    flipped += 1
                }
            }
            state.appendLog(actor: acting, character: .artist, summary: "Painted and flipped \(flipped) Painting tile\(flipped == 1 ? "" : "s") face up.")
            finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)

        case (.artistActionChoice(_, let visitedPath, _), .artistGift(let count)):
            let maxGifts = MovementCalculator.maxArtistGiftCount(for: acting, visitedPath: visitedPath, state: state)
            guard count >= 1 && count <= maxGifts else {
                throw GameRuleError.illegalSpaceAction("Cannot gift \(count) tile(s); maximum legal gifts is \(maxGifts).")
            }
            var giftedNames: [String] = []
            state.updatePlayer(acting) { player in
                var remaining = count
                for i in player.paintingTiles.indices where player.paintingTiles[i].state == .faceUp && remaining > 0 {
                    player.paintingTiles[i].state = .gifted
                    giftedNames.append(player.paintingTiles[i].landscape.displayName)
                    remaining -= 1
                }
            }
            state.appendLog(actor: acting, character: .artist, summary: "Gifted \(giftedNames.joined(separator: ", ")) Painting tile\(count == 1 ? "" : "s").")
            checkEndgameTriggers(state: &state)
            finishActionOrOfferHotSpring(actor: acting, die: die, wasHotSpringRepeat: isHotSpringRepeat, state: &state)

        default:
            throw GameRuleError.illegalSpaceAction("Action \(action) is not valid for pending space action \(pending).")
        }
    }

    // MARK: - Economy, Hot Spring, Endgame & Turn Progression

    private static func addCoins(
        _ amount: Int,
        to color: PlayerColor,
        character: CharacterType,
        state: inout GameState,
        logCoinGain: Bool = true
    ) {
        guard amount > 0 else { return }
        state.updatePlayer(color) { $0.coins += amount }
        if logCoinGain {
            state.appendLog(actor: color, character: character, summary: "Collected \(amount) coins.")
        }

        var slabsGained = 0
        while state.player(color).coins >= BoardTopology.coinsPerGoldSlab &&
              state.bankGoldSlabsRemaining > 0 &&
              state.player(color).goldSlabs < BoardTopology.goldSlabPoints.count {
            state.updatePlayer(color) { player in
                player.coins -= BoardTopology.coinsPerGoldSlab
                player.goldSlabs += 1
            }
            state.bankGoldSlabsRemaining -= 1
            slabsGained += 1
        }

        if slabsGained > 0 {
            let totalSlabs = state.player(color).goldSlabs
            state.appendLog(actor: color, character: character, summary: "Converted coins into \(slabsGained) Gold Slab\(slabsGained == 1 ? "" : "s") (total: \(totalSlabs)).")
            checkEndgameTriggers(state: &state)
        }
    }

    private static func handleSpendHotSpring(acting: PlayerColor, lastDie: CharacterDie, state: inout GameState) {
        state.hotSpringOwner = .board
        state.hotSpringEligiblePlayerThisTurn = nil
        state.appendLog(actor: acting, character: lastDie.character, summary: "Spent Hot Spring token to repeat \(lastDie.character.displayName) (\(lastDie.value)).")
        enterDestinationOrBlocked(acting: acting, die: lastDie, isHotSpringRepeat: true, state: &state)
    }

    private static func finishActionOrOfferHotSpring(
        actor: PlayerColor,
        die: CharacterDie,
        wasHotSpringRepeat: Bool,
        state: inout GameState
    ) {
        if !wasHotSpringRepeat,
           state.hotSpringOwner == .player(actor),
           state.hotSpringEligiblePlayerThisTurn == actor {
            state.phase = .awaitingHotSpringDecision(actingPlayer: actor, lastDie: die)
            return
        }
        advanceTurnAfterPick(state: &state)
    }

    private static func advanceTurnAfterPick(state: inout GameState) {
        switch state.currentPickIndex {
        case 0:
            state.currentPickIndex = 1
            state.phase = .awaitingDieSelection(actingPlayer: state.activePlayer.opponent, pickIndex: 1)
        case 1:
            state.currentPickIndex = 2
            state.phase = .awaitingDieSelection(actingPlayer: state.activePlayer, pickIndex: 2)
        default:
            if state.endgameTriggered {
                let summary = computeFinalScore(state: state)
                state.phase = .gameOver(summary: summary)
                if let winner = summary.winner {
                    let tieNote = summary.decidedByTiebreaker ? " (by coin tiebreaker)" : ""
                    state.appendLog(actor: winner, summary: "Journey complete! \(state.configuration.name(for: winner)) wins\(tieNote) with \(winner == .purple ? summary.purple.total : summary.green.total) VP.")
                } else {
                    state.appendLog(actor: state.activePlayer, summary: "Journey complete! Shared victory at \(summary.purple.total) VP.")
                }
            } else {
                state.turnNumber += 1
                state.activePlayer = state.activePlayer.opponent
                state.currentPickIndex = 0
                state.dice = CharacterType.allCases.map { CharacterDie(character: $0, value: 1, isUsed: false) }
                state.phase = .awaitingRoll(activePlayer: state.activePlayer)
            }
        }
    }

    private static func checkEndgameTriggers(state: inout GameState) {
        guard !state.endgameTriggered else { return }
        for color in PlayerColor.allCases {
            let p = state.player(color)
            let name = state.configuration.name(for: color)
            if p.templeTrack >= BoardTopology.templeMax {
                state.endgameTriggered = true
                state.endgameTriggerReason = "\(name) reached Temple 9"
                return
            }
            if p.gardenTrack >= BoardTopology.gardenMax {
                state.endgameTriggered = true
                state.endgameTriggerReason = "\(name) reached Garden 6"
                return
            }
            if p.goldSlabs >= BoardTopology.goldSlabPoints.count {
                state.endgameTriggered = true
                state.endgameTriggerReason = "\(name) filled all 6 Gold Slabs"
                return
            }
            if p.giftedPaintingCount >= BoardTopology.artistSlotPoints.count {
                state.endgameTriggered = true
                state.endgameTriggerReason = "\(name) gifted all 10 Paintings"
                return
            }
        }
    }

    public static func computeFinalScore(state: GameState) -> FinalScoreSummary {
        let p = state.purple.scoreBreakdown
        let g = state.green.scoreBreakdown
        if p.total > g.total {
            return FinalScoreSummary(purple: p, green: g, winner: .purple, decidedByTiebreaker: false)
        } else if g.total > p.total {
            return FinalScoreSummary(purple: p, green: g, winner: .green, decidedByTiebreaker: false)
        } else if p.coins > g.coins {
            return FinalScoreSummary(purple: p, green: g, winner: .purple, decidedByTiebreaker: true)
        } else if g.coins > p.coins {
            return FinalScoreSummary(purple: p, green: g, winner: .green, decidedByTiebreaker: true)
        } else {
            return FinalScoreSummary(purple: p, green: g, winner: nil, decidedByTiebreaker: false)
        }
    }
}
