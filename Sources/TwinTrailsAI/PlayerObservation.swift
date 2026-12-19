import Foundation
import TwinTrailsEngine

/// Publicly observable state of a single Painting tile.
/// Face-down tiles strictly omit `landscape` (always `nil`) so an AI cannot peek at hidden tiles.
public struct ObservedPaintingTile: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: Int
    public let state: PaintingTileState
    public let landscape: LandscapeType?

    public init(id: Int, state: PaintingTileState, landscape: LandscapeType?) {
        self.id = id
        self.state = state
        self.landscape = state == .faceDown ? nil : landscape
    }

    public init(from tile: PaintingTile) {
        self.id = tile.id
        self.state = tile.state
        self.landscape = tile.state == .faceDown ? nil : tile.landscape
    }
}

/// Publicly observable state of one traveler mat and meeple positions.
public struct ObservedPlayerState: Codable, Equatable, Hashable, Sendable {
    public let color: PlayerColor
    public let pilgrimNodeID: Int
    public let merchantNodeID: MerchantNodeID
    public let artistRegionID: Int

    public let templeTrack: Int
    public let gardenTrack: Int

    public let coins: Int
    public let wares: [WareType]
    public let wareCapacity: Int
    public let goldSlabs: Int

    public let paintingTiles: [ObservedPaintingTile]
    public let score: ScoreBreakdown

    public init(
        color: PlayerColor,
        pilgrimNodeID: Int,
        merchantNodeID: MerchantNodeID,
        artistRegionID: Int,
        templeTrack: Int,
        gardenTrack: Int,
        coins: Int,
        wares: [WareType],
        wareCapacity: Int,
        goldSlabs: Int,
        paintingTiles: [ObservedPaintingTile],
        score: ScoreBreakdown
    ) {
        self.color = color
        self.pilgrimNodeID = pilgrimNodeID
        self.merchantNodeID = merchantNodeID
        self.artistRegionID = artistRegionID
        self.templeTrack = templeTrack
        self.gardenTrack = gardenTrack
        self.coins = coins
        self.wares = wares
        self.wareCapacity = wareCapacity
        self.goldSlabs = goldSlabs
        self.paintingTiles = paintingTiles
        self.score = score
    }

    public var faceDownCount: Int {
        paintingTiles.filter { $0.state == .faceDown }.count
    }

    public var faceUpCount: Int {
        paintingTiles.filter { $0.state == .faceUp }.count
    }

    public var giftedCount: Int {
        paintingTiles.filter { $0.state == .gifted }.count
    }

    public var firstFaceUpLandscape: LandscapeType? {
        paintingTiles.first(where: { $0.state == .faceUp })?.landscape
    }
}

/// Unordered counts of Wares remaining in the bag, preserving public deduction without revealing draw order.
public struct WareBagCounts: Codable, Equatable, Hashable, Sendable {
    public let kimono: Int
    public let pottery: Int
    public let doll: Int
    public let fan: Int

    public init(kimono: Int, pottery: Int, doll: Int, fan: Int) {
        self.kimono = kimono
        self.pottery = pottery
        self.doll = doll
        self.fan = fan
    }

    public var total: Int {
        kimono + pottery + doll + fan
    }

    public func count(for ware: WareType) -> Int {
        switch ware {
        case .kimono: return kimono
        case .pottery: return pottery
        case .doll: return doll
        case .fan: return fan
        }
    }
}

/// Publicly observable pending space action. Drawn Wares are only revealed to the acting player.
public enum ObservedPendingSpaceAction: Codable, Equatable, Hashable, Sendable {
    case pilgrimConfirm(coastalNodeID: Int)
    case seashoreWaveChoice(availableKinds: [WaveTileKind])
    case robustMerchantOverflowDiscard(affectedPlayer: PlayerColor)
    case mountainTownConfirm(mountainTownID: Int, drawCount: Int)
    case mountainTownKeepWares(mountainTownID: Int, drawnWares: [WareType]?, drawnCount: Int, maxKeep: Int)
    case coastalTownSellWares(townIndex: Int, wareType: WareType, pricePerWare: Int, maxQuantity: Int)
    case artistActionChoice(regionID: Int, visitedPath: [Int], paintFlipCount: Int)
}

/// Publicly observable game phase without internal RNG or hidden opponent draws.
public enum ObservedGamePhase: Codable, Equatable, Hashable, Sendable {
    case awaitingRoll(activePlayer: PlayerColor)
    case awaitingDieSelection(actingPlayer: PlayerColor, pickIndex: Int)
    case awaitingDestination(actingPlayer: PlayerColor, die: CharacterDie, isHotSpringRepeat: Bool)
    case awaitingSpaceAction(actingPlayer: PlayerColor, pending: ObservedPendingSpaceAction, die: CharacterDie, isHotSpringRepeat: Bool)
    case awaitingHotSpringDecision(actingPlayer: PlayerColor, lastDie: CharacterDie)
    case gameOver(summary: FinalScoreSummary)
}

/// Fair, player-scoped observation of a Twin Trails match state.
/// Intentionally omits `SeededRNG`, ordered `wareBag`, and face-down Painting tile landscapes.
public struct PlayerObservation: Codable, Equatable, Hashable, Sendable {
    public let perspective: PlayerColor
    public let turnNumber: Int
    public let activePlayer: PlayerColor
    public let currentPickIndex: Int
    public let phase: ObservedGamePhase
    public let dice: [CharacterDie]
    public let endgameTriggered: Bool

    public let selfState: ObservedPlayerState
    public let opponentState: ObservedPlayerState

    public let boutiques: [BoutiqueToken]
    public let waveTileMode: WaveTileMode
    public let waveTiles: [WaveTileState]
    public let hotSpringOwner: HotSpringOwner
    public let hotSpringEligiblePlayerThisTurn: PlayerColor?
    public let bankGoldSlabsRemaining: Int
    public let wareBagRemainingCount: Int
    public let wareBagCounts: WareBagCounts

    public init(
        perspective: PlayerColor,
        turnNumber: Int,
        activePlayer: PlayerColor,
        currentPickIndex: Int,
        phase: ObservedGamePhase,
        dice: [CharacterDie],
        endgameTriggered: Bool,
        selfState: ObservedPlayerState,
        opponentState: ObservedPlayerState,
        boutiques: [BoutiqueToken],
        waveTileMode: WaveTileMode,
        waveTiles: [WaveTileState],
        hotSpringOwner: HotSpringOwner,
        hotSpringEligiblePlayerThisTurn: PlayerColor?,
        bankGoldSlabsRemaining: Int,
        wareBagRemainingCount: Int,
        wareBagCounts: WareBagCounts
    ) {
        self.perspective = perspective
        self.turnNumber = turnNumber
        self.activePlayer = activePlayer
        self.currentPickIndex = currentPickIndex
        self.phase = phase
        self.dice = dice
        self.endgameTriggered = endgameTriggered
        self.selfState = selfState
        self.opponentState = opponentState
        self.boutiques = boutiques
        self.waveTileMode = waveTileMode
        self.waveTiles = waveTiles
        self.hotSpringOwner = hotSpringOwner
        self.hotSpringEligiblePlayerThisTurn = hotSpringEligiblePlayerThisTurn
        self.bankGoldSlabsRemaining = bankGoldSlabsRemaining
        self.wareBagRemainingCount = wareBagRemainingCount
        self.wareBagCounts = wareBagCounts
    }
}

/// Converts a full engine `GameState` into a fair `PlayerObservation` and a fixed-length numeric feature vector.
public enum ObservationEncoder {
    /// Fixed dimensionality of `encodeFeatures(_:)`.
    public static let featureDimension: Int = 139

    public static func observe(state: GameState, for explicitPerspective: PlayerColor? = nil) -> PlayerObservation {
        let perspective = explicitPerspective ?? state.currentActor ?? state.activePlayer
        let opponent = perspective.opponent

        let selfState = makeObservedPlayer(state.player(perspective), wareCapacity: state.wareCapacity(for: perspective))
        let opponentState = makeObservedPlayer(state.player(opponent), wareCapacity: state.wareCapacity(for: opponent))
        let observedPhase = makeObservedPhase(state.phase, perspective: perspective)

        // Public deduction of remaining Wares by type.
        // If another player is mid-draw at a Mountain Town, do not subtract their hidden drawn hand from public counts.
        let hiddenDrawnWares: [WareType]
        if case .awaitingSpaceAction(let acting, .mountainTownKeepWares(_, let drawn, _), _, _) = state.phase,
           acting != perspective {
            hiddenDrawnWares = drawn
        } else {
            hiddenDrawnWares = []
        }

        var counts: [WareType: Int] = [:]
        for ware in WareType.allCases {
            counts[ware] = 0
        }
        for ware in state.wareBag {
            counts[ware, default: 0] += 1
        }
        for ware in hiddenDrawnWares {
            counts[ware, default: 0] += 1
        }
        let bagCounts = WareBagCounts(
            kimono: counts[.kimono, default: 0],
            pottery: counts[.pottery, default: 0],
            doll: counts[.doll, default: 0],
            fan: counts[.fan, default: 0]
        )

        return PlayerObservation(
            perspective: perspective,
            turnNumber: state.turnNumber,
            activePlayer: state.activePlayer,
            currentPickIndex: state.currentPickIndex,
            phase: observedPhase,
            dice: state.dice,
            endgameTriggered: state.endgameTriggered,
            selfState: selfState,
            opponentState: opponentState,
            boutiques: state.boutiques,
            waveTileMode: state.configuration.waveTileMode,
            waveTiles: state.waveTiles,
            hotSpringOwner: state.hotSpringOwner,
            hotSpringEligiblePlayerThisTurn: state.hotSpringEligiblePlayerThisTurn,
            bankGoldSlabsRemaining: state.bankGoldSlabsRemaining,
            wareBagRemainingCount: state.wareBag.count,
            wareBagCounts: bagCounts
        )
    }

    public static func encodeFeatures(_ obs: PlayerObservation, topology: BoardTopology = .standard) -> [Float] {
        var f: [Float] = []
        f.reserveCapacity(featureDimension)

        // 1. Turn & phase scalars (10 floats)
        f.append(min(Float(obs.turnNumber) / 20.0, 1.0))
        f.append(Float(obs.currentPickIndex) / 2.0)
        f.append(obs.activePlayer == obs.perspective ? 1.0 : 0.0)
        f.append(obs.endgameTriggered ? 1.0 : 0.0)

        let phaseIndex: Int
        let selectedCharacter: CharacterType?
        switch obs.phase {
        case .awaitingRoll:
            phaseIndex = 0
            selectedCharacter = nil
        case .awaitingDieSelection:
            phaseIndex = 1
            selectedCharacter = nil
        case .awaitingDestination(_, let die, _):
            phaseIndex = 2
            selectedCharacter = die.character
        case .awaitingSpaceAction(_, _, let die, _):
            phaseIndex = 3
            selectedCharacter = die.character
        case .awaitingHotSpringDecision(_, let lastDie):
            phaseIndex = 4
            selectedCharacter = lastDie.character
        case .gameOver:
            phaseIndex = 5
            selectedCharacter = nil
        }
        for i in 0..<6 {
            f.append(i == phaseIndex ? 1.0 : 0.0)
        }

        // 2. Dice state (9 floats: 3 characters x [value/3, isUsed, isSelected])
        for character in CharacterType.allCases {
            let die = obs.dice.first(where: { $0.character == character })
            f.append(Float(die?.value ?? 1) / 3.0)
            f.append((die?.isUsed ?? false) ? 1.0 : 0.0)
            f.append(selectedCharacter == character ? 1.0 : 0.0)
        }

        // 3. Self player state (35 floats)
        appendPlayerFeatures(obs.selfState, topology: topology, into: &f)

        // 4. Opponent player state (35 floats)
        appendPlayerFeatures(obs.opponentState, topology: topology, into: &f)

        // 5. Score differentials (5 floats)
        f.append(Float(obs.selfState.score.total - obs.opponentState.score.total) / 50.0)
        f.append(Float(obs.selfState.score.faith - obs.opponentState.score.faith) / 30.0)
        f.append(Float(obs.selfState.score.commerce - obs.opponentState.score.commerce) / 30.0)
        f.append(Float(obs.selfState.score.culture - obs.opponentState.score.culture) / 30.0)
        f.append(Float(obs.selfState.coins - obs.opponentState.coins) / 10.0)

        // 6. Boutiques across 8 coastal towns (16 floats)
        for idx in 0..<8 {
            if idx < obs.boutiques.count {
                let b = obs.boutiques[idx]
                f.append(Float(b.ware.sortOrder) / 3.0)
                f.append(Float(b.value) / 4.0)
            } else {
                f.append(0.0)
                f.append(0.0)
            }
        }

        // 7. Wave tiles (1 + 6 * 3 = 19 floats)
        f.append(obs.waveTiles.isEmpty ? 0.0 : 1.0)
        for power in WaveTilePower.allCases {
            if let tile = obs.waveTiles.first(where: { $0.power == power }) {
                f.append(1.0)
                f.append(tile.owner == .player(obs.perspective) ? 1.0 : 0.0)
                f.append(tile.owner == .player(obs.perspective.opponent) ? 1.0 : 0.0)
            } else {
                f.append(0.0)
                f.append(0.0)
                f.append(0.0)
            }
        }

        // 8. Hot Spring state (4 floats)
        f.append(obs.hotSpringOwner == .board ? 1.0 : 0.0)
        f.append(obs.hotSpringOwner == .player(obs.perspective) ? 1.0 : 0.0)
        f.append(obs.hotSpringOwner == .player(obs.perspective.opponent) ? 1.0 : 0.0)
        f.append(obs.hotSpringEligiblePlayerThisTurn == obs.perspective ? 1.0 : 0.0)

        // 9. Bank & Ware bag counts (6 floats)
        f.append(Float(obs.bankGoldSlabsRemaining) / Float(BoardTopology.totalGoldSlabsInBank))
        f.append(Float(obs.wareBagRemainingCount) / 26.0)
        for ware in WareType.allCases {
            f.append(Float(obs.wareBagCounts.count(for: ware)) / Float(ware.initialBagCount))
        }

        assert(f.count == featureDimension, "Expected \(featureDimension) features, got \(f.count)")
        return f
    }

    private static func appendPlayerFeatures(
        _ player: ObservedPlayerState,
        topology: BoardTopology,
        into f: inout [Float]
    ) {
        let coastalCount = max(topology.coastalNodes.count, 1)
        let angle = (2.0 * Float.pi * Float(player.pilgrimNodeID)) / Float(coastalCount)
        f.append(Float(player.pilgrimNodeID) / Float(max(coastalCount - 1, 1)))
        f.append(cos(angle))
        f.append(sin(angle))

        switch player.merchantNodeID {
        case .coastalTown(let idx):
            f.append(1.0)
            f.append(Float(idx) / 7.0)
        case .mountainTown(let idx):
            f.append(0.0)
            f.append(Float(idx) / 3.0)
        }

        let regionCount = max(topology.regions.count, 1)
        f.append(Float(player.artistRegionID) / Float(max(regionCount - 1, 1)))
        let regionLandscape: LandscapeType? = (player.artistRegionID >= 0 && player.artistRegionID < topology.regions.count)
            ? topology.regions[player.artistRegionID].landscape
            : nil
        for landscape in LandscapeType.allCases {
            f.append(regionLandscape == landscape ? 1.0 : 0.0)
        }

        f.append(Float(player.templeTrack) / Float(BoardTopology.templeMax))
        f.append(Float(player.gardenTrack) / Float(BoardTopology.gardenMax))
        f.append(Float(player.score.faith) / 54.0)

        f.append(min(Float(player.coins) / 10.0, 2.0))
        f.append(Float(player.goldSlabs) / Float(BoardTopology.goldSlabPoints.count))
        f.append(Float(player.score.commerce) / 45.0)

        for ware in WareType.allCases {
            let cnt = player.wares.filter { $0 == ware }.count
            f.append(Float(cnt) / 6.0)
        }
        f.append(Float(player.wares.count) / 6.0)
        f.append(Float(player.wareCapacity) / 6.0)

        f.append(Float(player.giftedCount) / 10.0)
        f.append(Float(player.faceUpCount) / 10.0)
        f.append(Float(player.faceDownCount) / 10.0)
        f.append(Float(player.score.culture) / 40.0)

        let nextFaceUp = player.firstFaceUpLandscape
        for landscape in LandscapeType.allCases {
            f.append(nextFaceUp == landscape ? 1.0 : 0.0)
        }

        for landscape in LandscapeType.allCases {
            let faceUpMatches = player.paintingTiles.filter { $0.state == .faceUp && $0.landscape == landscape }.count
            f.append(Float(faceUpMatches) / 3.0)
        }

        f.append(Float(player.score.total) / 100.0)
    }

    private static func makeObservedPlayer(_ player: PlayerState, wareCapacity: Int) -> ObservedPlayerState {
        ObservedPlayerState(
            color: player.color,
            pilgrimNodeID: player.pilgrimNodeID,
            merchantNodeID: player.merchantNodeID,
            artistRegionID: player.artistRegionID,
            templeTrack: player.templeTrack,
            gardenTrack: player.gardenTrack,
            coins: player.coins,
            wares: player.wares,
            wareCapacity: wareCapacity,
            goldSlabs: player.goldSlabs,
            paintingTiles: player.paintingTiles.map { ObservedPaintingTile(from: $0) },
            score: player.scoreBreakdown
        )
    }

    private static func makeObservedPhase(_ phase: GamePhase, perspective: PlayerColor) -> ObservedGamePhase {
        switch phase {
        case .awaitingRoll(let active):
            return .awaitingRoll(activePlayer: active)
        case .awaitingDieSelection(let acting, let pickIndex):
            return .awaitingDieSelection(actingPlayer: acting, pickIndex: pickIndex)
        case .awaitingDestination(let acting, let die, let isHotSpringRepeat):
            return .awaitingDestination(actingPlayer: acting, die: die, isHotSpringRepeat: isHotSpringRepeat)
        case .awaitingSpaceAction(let acting, let pending, let die, let isHotSpringRepeat):
            let observedPending: ObservedPendingSpaceAction
            switch pending {
            case .pilgrimConfirm(let coastalNodeID):
                observedPending = .pilgrimConfirm(coastalNodeID: coastalNodeID)
            case .seashoreWaveChoice(let availableKinds):
                observedPending = .seashoreWaveChoice(availableKinds: availableKinds)
            case .robustMerchantOverflowDiscard(let affectedPlayer, _, _, _):
                observedPending = .robustMerchantOverflowDiscard(affectedPlayer: affectedPlayer)
            case .mountainTownConfirm(let mountainTownID, let drawCount):
                observedPending = .mountainTownConfirm(mountainTownID: mountainTownID, drawCount: drawCount)
            case .mountainTownKeepWares(let mountainTownID, let drawnWares, let maxKeep):
                observedPending = .mountainTownKeepWares(
                    mountainTownID: mountainTownID,
                    drawnWares: acting == perspective ? drawnWares : nil,
                    drawnCount: drawnWares.count,
                    maxKeep: maxKeep
                )
            case .coastalTownSellWares(let townIndex, let wareType, let pricePerWare, let maxQuantity):
                observedPending = .coastalTownSellWares(
                    townIndex: townIndex,
                    wareType: wareType,
                    pricePerWare: pricePerWare,
                    maxQuantity: maxQuantity
                )
            case .artistActionChoice(let regionID, let visitedPath, let paintFlipCount):
                observedPending = .artistActionChoice(
                    regionID: regionID,
                    visitedPath: visitedPath,
                    paintFlipCount: paintFlipCount
                )
            }
            return .awaitingSpaceAction(
                actingPlayer: acting,
                pending: observedPending,
                die: die,
                isHotSpringRepeat: isHotSpringRepeat
            )
        case .awaitingHotSpringDecision(let acting, let lastDie):
            return .awaitingHotSpringDecision(actingPlayer: acting, lastDie: lastDie)
        case .gameOver(let summary):
            return .gameOver(summary: summary)
        }
    }
}
