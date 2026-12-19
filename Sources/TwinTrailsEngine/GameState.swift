import Foundation

public struct PlayerState: Codable, Equatable, Hashable, Sendable {
    public let color: PlayerColor
    public var pilgrimNodeID: Int
    public var merchantNodeID: MerchantNodeID
    public var artistRegionID: Int

    public var templeTrack: Int
    public var gardenTrack: Int

    public var coins: Int
    public var wares: [WareType]
    public var goldSlabs: Int

    /// 10 slots in strict reading order (0...4 top row, 5...9 bottom row).
    public var paintingTiles: [PaintingTile]

    public init(
        color: PlayerColor,
        pilgrimNodeID: Int,
        merchantNodeID: MerchantNodeID,
        artistRegionID: Int,
        templeTrack: Int = 1,
        gardenTrack: Int = 1,
        coins: Int = 0,
        wares: [WareType] = [],
        goldSlabs: Int = 0,
        paintingTiles: [PaintingTile]
    ) {
        self.color = color
        self.pilgrimNodeID = pilgrimNodeID
        self.merchantNodeID = merchantNodeID
        self.artistRegionID = artistRegionID
        self.templeTrack = templeTrack
        self.gardenTrack = gardenTrack
        self.coins = coins
        self.wares = wares.sorted()
        self.goldSlabs = goldSlabs
        self.paintingTiles = paintingTiles
    }

    public var giftedPaintingCount: Int {
        paintingTiles.filter { $0.state == .gifted }.count
    }

    public var firstFaceUpPaintingIndex: Int? {
        paintingTiles.firstIndex(where: { $0.state == .faceUp })
    }

    public var faceDownPaintingIndices: [Int] {
        paintingTiles.indices.filter { paintingTiles[$0].state == .faceDown }
    }

    public var faithPoints: Int {
        templeTrack * gardenTrack
    }

    public var commercePoints: Int {
        guard goldSlabs > 0 else { return 0 }
        let idx = min(goldSlabs, BoardTopology.goldSlabPoints.count) - 1
        return BoardTopology.goldSlabPoints[idx]
    }

    public var culturePoints: Int {
        let gifted = giftedPaintingCount
        guard gifted > 0 else { return 0 }
        let idx = min(gifted, BoardTopology.artistSlotPoints.count) - 1
        return BoardTopology.artistSlotPoints[idx]
    }

    public var scoreBreakdown: ScoreBreakdown {
        ScoreBreakdown(
            faith: faithPoints,
            commerce: commercePoints,
            culture: culturePoints,
            coins: coins
        )
    }

    public static func initialPaintingLandscapes(for color: PlayerColor) -> [LandscapeType] {
        switch color {
        case .purple:
            return [.moon, .moon, .moon, .waterfall, .waterfall, .waterfall, .mountain, .mountain, .bamboo, .bamboo]
        case .green:
            return [.moon, .moon, .waterfall, .waterfall, .mountain, .mountain, .mountain, .bamboo, .bamboo, .bamboo]
        }
    }
}

public enum PendingSpaceAction: Codable, Equatable, Hashable, Sendable {
    case pilgrimConfirm(coastalNodeID: Int)
    case seashoreWaveChoice(availableKinds: [WaveTileKind])
    case robustMerchantOverflowDiscard(affectedPlayer: PlayerColor, resumeActor: PlayerColor, resumeDie: CharacterDie, resumeWasHotSpring: Bool)
    case mountainTownConfirm(mountainTownID: Int, drawCount: Int)
    case mountainTownKeepWares(mountainTownID: Int, drawnWares: [WareType], maxKeep: Int)
    case coastalTownSellWares(townIndex: Int, wareType: WareType, pricePerWare: Int, maxQuantity: Int)
    case artistActionChoice(regionID: Int, visitedPath: [Int], paintFlipCount: Int)
}

public enum GamePhase: Codable, Equatable, Hashable, Sendable {
    case awaitingRoll(activePlayer: PlayerColor)
    case awaitingDieSelection(actingPlayer: PlayerColor, pickIndex: Int)
    case awaitingDestination(actingPlayer: PlayerColor, die: CharacterDie, isHotSpringRepeat: Bool)
    case awaitingSpaceAction(actingPlayer: PlayerColor, pending: PendingSpaceAction, die: CharacterDie, isHotSpringRepeat: Bool)
    case awaitingHotSpringDecision(actingPlayer: PlayerColor, lastDie: CharacterDie)
    case gameOver(summary: FinalScoreSummary)
}

public struct GameState: Codable, Equatable, Sendable {
    public let configuration: MatchConfiguration
    public var topology: BoardTopology
    public var rng: SeededRNG

    public var turnNumber: Int
    public var activePlayer: PlayerColor
    public var currentPickIndex: Int
    public var phase: GamePhase

    public var dice: [CharacterDie]
    public var purple: PlayerState
    public var green: PlayerState

    /// Boutique tokens indexed by coastalTownIndex (0...7).
    public var boutiques: [BoutiqueToken]
    public var wareBag: [WareType]
    public var waveTiles: [WaveTileState]
    public var hotSpringOwner: HotSpringOwner
    /// Records who held the Hot Spring token at the beginning of the current turn (eligible to spend this turn).
    public var hotSpringEligiblePlayerThisTurn: PlayerColor?
    public var bankGoldSlabsRemaining: Int

    public var endgameTriggered: Bool
    public var endgameTriggerReason: String?

    public var moveLog: [MoveLogEntry]

    public init(
        configuration: MatchConfiguration,
        topology: BoardTopology,
        rng: SeededRNG,
        turnNumber: Int,
        activePlayer: PlayerColor,
        currentPickIndex: Int,
        phase: GamePhase,
        dice: [CharacterDie],
        purple: PlayerState,
        green: PlayerState,
        boutiques: [BoutiqueToken],
        wareBag: [WareType],
        waveTiles: [WaveTileState],
        hotSpringOwner: HotSpringOwner,
        hotSpringEligiblePlayerThisTurn: PlayerColor?,
        bankGoldSlabsRemaining: Int,
        endgameTriggered: Bool,
        endgameTriggerReason: String?,
        moveLog: [MoveLogEntry]
    ) {
        self.configuration = configuration
        self.topology = topology
        self.rng = rng
        self.turnNumber = turnNumber
        self.activePlayer = activePlayer
        self.currentPickIndex = currentPickIndex
        self.phase = phase
        self.dice = dice
        self.purple = purple
        self.green = green
        self.boutiques = boutiques
        self.wareBag = wareBag
        self.waveTiles = waveTiles
        self.hotSpringOwner = hotSpringOwner
        self.hotSpringEligiblePlayerThisTurn = hotSpringEligiblePlayerThisTurn
        self.bankGoldSlabsRemaining = bankGoldSlabsRemaining
        self.endgameTriggered = endgameTriggered
        self.endgameTriggerReason = endgameTriggerReason
        self.moveLog = moveLog
    }

    public func player(_ color: PlayerColor) -> PlayerState {
        color == .purple ? purple : green
    }

    public mutating func updatePlayer(_ color: PlayerColor, _ body: (inout PlayerState) -> Void) {
        if color == .purple {
            body(&purple)
        } else {
            body(&green)
        }
    }

    public var currentActor: PlayerColor? {
        switch phase {
        case .awaitingRoll(let active):
            return active
        case .awaitingDieSelection(let acting, _):
            return acting
        case .awaitingDestination(let acting, _, _):
            return acting
        case .awaitingSpaceAction(let acting, _, _, _):
            return acting
        case .awaitingHotSpringDecision(let acting, _):
            return acting
        case .gameOver:
            return nil
        }
    }

    public func ownedWavePowers(for color: PlayerColor) -> Set<WaveTilePower> {
        var powers: Set<WaveTilePower> = []
        for tile in waveTiles where tile.owner == .player(color) {
            powers.insert(tile.power)
        }
        return powers
    }

    public func hasWavePower(_ power: WaveTilePower, for color: PlayerColor) -> Bool {
        waveTiles.contains { $0.owner == .player(color) && $0.power == power }
    }

    public func wareCapacity(for color: PlayerColor) -> Int {
        hasWavePower(.robustMerchant, for: color)
            ? BoardTopology.robustWareCapacity
            : BoardTopology.standardWareCapacity
    }

    public func isCoastalNodeOccupied(_ coastalNodeID: Int) -> Bool {
        if purple.pilgrimNodeID == coastalNodeID || green.pilgrimNodeID == coastalNodeID {
            return true
        }
        if let townIndex = topology.coastalNode(coastalNodeID).coastalTownIndex {
            let merchantNode = MerchantNodeID.coastalTown(townIndex)
            if purple.merchantNodeID == merchantNode || green.merchantNodeID == merchantNode {
                return true
            }
        }
        return false
    }

    public func isCoastalTownOccupied(_ townIndex: Int) -> Bool {
        let coastalID = topology.coastalNodeID(forCoastalTown: townIndex)
        return isCoastalNodeOccupied(coastalID)
    }

    public func liveScore(for color: PlayerColor) -> ScoreBreakdown {
        player(color).scoreBreakdown
    }

    public mutating func appendLog(actor: PlayerColor, character: CharacterType? = nil, summary: String) {
        let entry = MoveLogEntry(
            id: moveLog.count + 1,
            turn: turnNumber,
            pickIndex: currentPickIndex >= 0 && currentPickIndex <= 2 ? currentPickIndex : nil,
            actor: actor,
            character: character,
            summary: summary
        )
        moveLog.append(entry)
    }

    public static func newMatch(
        configuration: MatchConfiguration = MatchConfiguration(),
        topology: BoardTopology = .standard
    ) -> GameState {
        let seed = configuration.seed ?? UInt64.random(in: 1...UInt64.max)
        var rng = SeededRNG(seed: seed)

        var boutiques = BoutiqueToken.standardSet
        boutiques.shuffle(using: &rng)

        var wareBag: [WareType] = []
        for ware in WareType.allCases {
            wareBag.append(contentsOf: Array(repeating: ware, count: ware.initialBagCount))
        }
        wareBag.shuffle(using: &rng)

        let waveTiles: [WaveTileState]
        switch configuration.waveTileMode {
        case .disabled:
            waveTiles = []
        case .random:
            waveTiles = WaveTileKind.allCases.map { kind in
                let side: WaveTileSide = Bool.random(using: &rng) ? .sideA : .sideB
                return WaveTileState(kind: kind, side: side, owner: .board)
            }
        case .manual(let pilgrimSide, let merchantSide, let artistSide):
            waveTiles = [
                WaveTileState(kind: .pilgrim, side: pilgrimSide, owner: .board),
                WaveTileState(kind: .merchant, side: merchantSide, owner: .board),
                WaveTileState(kind: .artist, side: artistSide, owner: .board)
            ]
        }

        func makePlayerState(color: PlayerColor) -> PlayerState {
            let start = topology.startingPositions(for: color)
            var landscapes = PlayerState.initialPaintingLandscapes(for: color)
            landscapes.shuffle(using: &rng)
            let tiles = landscapes.enumerated().map { idx, landscape in
                PaintingTile(id: idx, landscape: landscape, state: .faceDown)
            }
            return PlayerState(
                color: color,
                pilgrimNodeID: start.pilgrimCoastalNodeID,
                merchantNodeID: start.merchantNodeID,
                artistRegionID: start.artistRegionID,
                paintingTiles: tiles
            )
        }

        let purpleState = makePlayerState(color: .purple)
        let greenState = makePlayerState(color: .green)
        let firstPlayer = configuration.compassPlayer

        let initialDice = CharacterType.allCases.map { CharacterDie(character: $0, value: 1, isUsed: false) }

        return GameState(
            configuration: configuration,
            topology: topology,
            rng: rng,
            turnNumber: 1,
            activePlayer: firstPlayer,
            currentPickIndex: 0,
            phase: .awaitingRoll(activePlayer: firstPlayer),
            dice: initialDice,
            purple: purpleState,
            green: greenState,
            boutiques: boutiques,
            wareBag: wareBag,
            waveTiles: waveTiles,
            hotSpringOwner: .board,
            hotSpringEligiblePlayerThisTurn: nil,
            bankGoldSlabsRemaining: BoardTopology.totalGoldSlabsInBank,
            endgameTriggered: false,
            endgameTriggerReason: nil,
            moveLog: []
        )
    }
}
