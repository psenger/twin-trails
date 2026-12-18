import Foundation

public enum PlayerColor: String, Codable, CaseIterable, Hashable, Sendable {
    case purple
    case green

    public var opponent: PlayerColor {
        self == .purple ? .green : .purple
    }

    public var displayName: String {
        switch self {
        case .purple: return "Purple"
        case .green: return "Green"
        }
    }
}

public enum CharacterType: String, Codable, CaseIterable, Hashable, Sendable {
    case pilgrim
    case merchant
    case artist

    public var displayName: String {
        switch self {
        case .pilgrim: return "Pilgrim"
        case .merchant: return "Merchant"
        case .artist: return "Artist"
        }
    }
}

public enum WareType: String, Codable, CaseIterable, Hashable, Sendable {
    case kimono
    case pottery
    case doll
    case fan

    public var displayName: String {
        switch self {
        case .kimono: return "Kimono"
        case .pottery: return "Pottery"
        case .doll: return "Doll"
        case .fan: return "Fan"
        }
    }

    public var initialBagCount: Int {
        switch self {
        case .kimono: return 5
        case .pottery: return 6
        case .doll: return 7
        case .fan: return 8
        }
    }
}

public enum LandscapeType: String, Codable, CaseIterable, Hashable, Sendable {
    case mountain
    case waterfall
    case bamboo
    case moon

    public var displayName: String {
        switch self {
        case .mountain: return "Mountain"
        case .waterfall: return "Waterfall"
        case .bamboo: return "Bamboo"
        case .moon: return "Moon"
        }
    }
}

public enum WaveTileKind: String, Codable, CaseIterable, Hashable, Sendable {
    case pilgrim
    case merchant
    case artist

    public var character: CharacterType {
        switch self {
        case .pilgrim: return .pilgrim
        case .merchant: return .merchant
        case .artist: return .artist
        }
    }
}

public enum WaveTileSide: String, Codable, CaseIterable, Hashable, Sendable {
    case sideA
    case sideB
}

public enum WaveTilePower: String, Codable, CaseIterable, Hashable, Sendable {
    case tranquilPilgrim
    case hastyPilgrim
    case craftyMerchant
    case robustMerchant
    case proficientArtist
    case inspiredArtist

    public var kind: WaveTileKind {
        switch self {
        case .tranquilPilgrim, .hastyPilgrim: return .pilgrim
        case .craftyMerchant, .robustMerchant: return .merchant
        case .proficientArtist, .inspiredArtist: return .artist
        }
    }

    public var side: WaveTileSide {
        switch self {
        case .tranquilPilgrim, .craftyMerchant, .proficientArtist: return .sideA
        case .hastyPilgrim, .robustMerchant, .inspiredArtist: return .sideB
        }
    }

    public var title: String {
        switch self {
        case .tranquilPilgrim: return "Tranquil Pilgrim"
        case .hastyPilgrim: return "Hasty Pilgrim"
        case .craftyMerchant: return "Crafty Merchant"
        case .robustMerchant: return "Robust Merchant"
        case .proficientArtist: return "Proficient Artist"
        case .inspiredArtist: return "Inspired Artist"
        }
    }

    public var summary: String {
        switch self {
        case .tranquilPilgrim:
            return "Move your Pilgrim 1 fewer space (minimum 1)."
        case .hastyPilgrim:
            return "Move your Pilgrim 1 extra space beyond the die roll."
        case .craftyMerchant:
            return "Gain +1 extra coin for each Ware sold at a Coastal Town."
        case .robustMerchant:
            return "Draw +1 extra Ware at Mountain Towns and store up to 6 Wares."
        case .proficientArtist:
            return "Flip +1 extra Painting tile face up when taking the Paint action."
        case .inspiredArtist:
            return "Gift sequential face-up tiles matching any regions visited during your move (up to 1 per visited region)."
        }
    }

    public static func forTile(kind: WaveTileKind, side: WaveTileSide) -> WaveTilePower {
        switch (kind, side) {
        case (.pilgrim, .sideA): return .tranquilPilgrim
        case (.pilgrim, .sideB): return .hastyPilgrim
        case (.merchant, .sideA): return .craftyMerchant
        case (.merchant, .sideB): return .robustMerchant
        case (.artist, .sideA): return .proficientArtist
        case (.artist, .sideB): return .inspiredArtist
        }
    }
}

public enum WaveTileMode: Codable, Equatable, Hashable, Sendable {
    case random
    case manual(pilgrim: WaveTileSide, merchant: WaveTileSide, artist: WaveTileSide)
    case disabled
}

public enum WaveTileOwner: Codable, Equatable, Hashable, Sendable {
    case board
    case player(PlayerColor)
}

public struct WaveTileState: Codable, Equatable, Hashable, Sendable {
    public let kind: WaveTileKind
    public let side: WaveTileSide
    public var owner: WaveTileOwner

    public var power: WaveTilePower {
        WaveTilePower.forTile(kind: kind, side: side)
    }

    public init(kind: WaveTileKind, side: WaveTileSide, owner: WaveTileOwner = .board) {
        self.kind = kind
        self.side = side
        self.owner = owner
    }
}

public struct BoutiqueToken: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: Int
    public let ware: WareType
    public let value: Int

    public init(id: Int, ware: WareType, value: Int) {
        self.id = id
        self.ware = ware
        self.value = value
    }

    public static let standardSet: [BoutiqueToken] = [
        BoutiqueToken(id: 0, ware: .kimono, value: 3),
        BoutiqueToken(id: 1, ware: .kimono, value: 4),
        BoutiqueToken(id: 2, ware: .pottery, value: 3),
        BoutiqueToken(id: 3, ware: .pottery, value: 4),
        BoutiqueToken(id: 4, ware: .doll, value: 2),
        BoutiqueToken(id: 5, ware: .doll, value: 3),
        BoutiqueToken(id: 6, ware: .fan, value: 2),
        BoutiqueToken(id: 7, ware: .fan, value: 2)
    ]
}

public enum PaintingTileState: String, Codable, Equatable, Hashable, Sendable {
    case faceDown
    case faceUp
    case gifted
}

public struct PaintingTile: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: Int
    public let landscape: LandscapeType
    public var state: PaintingTileState

    public init(id: Int, landscape: LandscapeType, state: PaintingTileState = .faceDown) {
        self.id = id
        self.landscape = landscape
        self.state = state
    }
}

public struct CharacterDie: Codable, Equatable, Hashable, Sendable, Identifiable {
    public static let faces: [Int] = [1, 1, 2, 2, 3, 3]

    public let character: CharacterType
    public var value: Int
    public var isUsed: Bool

    public var id: CharacterType { character }

    public init(character: CharacterType, value: Int = 1, isUsed: Bool = false) {
        self.character = character
        self.value = value
        self.isUsed = isUsed
    }
}

public enum HotSpringOwner: Codable, Equatable, Hashable, Sendable {
    case board
    case player(PlayerColor)
}

public struct MoveLogEntry: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: Int
    public let turn: Int
    public let pickIndex: Int?
    public let actor: PlayerColor
    public let character: CharacterType?
    public let summary: String

    public init(
        id: Int,
        turn: Int,
        pickIndex: Int?,
        actor: PlayerColor,
        character: CharacterType?,
        summary: String
    ) {
        self.id = id
        self.turn = turn
        self.pickIndex = pickIndex
        self.actor = actor
        self.character = character
        self.summary = summary
    }
}

public struct ScoreBreakdown: Codable, Equatable, Hashable, Sendable {
    public let faith: Int
    public let commerce: Int
    public let culture: Int
    public let total: Int
    public let coins: Int

    public init(faith: Int, commerce: Int, culture: Int, coins: Int) {
        self.faith = faith
        self.commerce = commerce
        self.culture = culture
        self.total = faith + commerce + culture
        self.coins = coins
    }
}

public struct FinalScoreSummary: Codable, Equatable, Hashable, Sendable {
    public let purple: ScoreBreakdown
    public let green: ScoreBreakdown
    public let winner: PlayerColor?
    public let decidedByTiebreaker: Bool

    public init(
        purple: ScoreBreakdown,
        green: ScoreBreakdown,
        winner: PlayerColor?,
        decidedByTiebreaker: Bool
    ) {
        self.purple = purple
        self.green = green
        self.winner = winner
        self.decidedByTiebreaker = decidedByTiebreaker
    }
}

public struct MatchConfiguration: Codable, Equatable, Hashable, Sendable {
    public var purpleName: String
    public var greenName: String
    public var compassPlayer: PlayerColor
    public var waveTileMode: WaveTileMode
    public var seed: UInt64?

    public init(
        purpleName: String = "Purple",
        greenName: String = "Green",
        compassPlayer: PlayerColor = .purple,
        waveTileMode: WaveTileMode = .random,
        seed: UInt64? = nil
    ) {
        self.purpleName = purpleName
        self.greenName = greenName
        self.compassPlayer = compassPlayer
        self.waveTileMode = waveTileMode
        self.seed = seed
    }

    public func name(for color: PlayerColor) -> String {
        switch color {
        case .purple: return purpleName.isEmpty ? "Purple" : purpleName
        case .green: return greenName.isEmpty ? "Green" : greenName
        }
    }
}

/// Deterministic SplitMix64 PRNG with Codable state for reproducible matches and Save/Resume.
public struct SeededRNG: RandomNumberGenerator, Codable, Equatable, Hashable, Sendable {
    public private(set) var state: UInt64

    public init(seed: UInt64) {
        self.state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
