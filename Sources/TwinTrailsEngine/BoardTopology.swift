import Foundation

public struct BoardPoint: Codable, Equatable, Hashable, Sendable {
    /// Normalized X in [0, 1] relative to 1200x760 board coordinate space.
    public let x: Double
    /// Normalized Y in [0, 1] relative to 1200x760 board coordinate space.
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public static func fromBoardPixels(x: Double, y: Double) -> BoardPoint {
        BoardPoint(x: x / BoardTopology.referenceWidth, y: y / BoardTopology.referenceHeight)
    }
}

public enum CoastalSpaceKind: Codable, Equatable, Hashable, Sendable {
    case temple
    case garden
    case seashore
    case hotSpring
    case coastalTown(townIndex: Int)
}

public struct CoastalNode: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: Int
    public let kind: CoastalSpaceKind
    public let name: String
    public let position: BoardPoint
    public let borderingRegions: [Int]

    public init(
        id: Int,
        kind: CoastalSpaceKind,
        name: String,
        position: BoardPoint,
        borderingRegions: [Int]
    ) {
        self.id = id
        self.kind = kind
        self.name = name
        self.position = position
        self.borderingRegions = borderingRegions
    }

    public var coastalTownIndex: Int? {
        if case .coastalTown(let idx) = kind { return idx }
        return nil
    }
}

public enum MerchantNodeID: Codable, Equatable, Hashable, Sendable, Identifiable {
    case coastalTown(Int)   // 0...7
    case mountainTown(Int)  // 0...3

    public var id: String {
        switch self {
        case .coastalTown(let idx): return "C\(idx)"
        case .mountainTown(let idx): return "M\(idx)"
        }
    }

    public var isCoastalTown: Bool {
        if case .coastalTown = self { return true }
        return false
    }
}

public struct MountainTown: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: Int
    public let name: String
    public let drawValue: Int
    public let position: BoardPoint
    public let borderingRegions: [Int]

    public init(
        id: Int,
        name: String,
        drawValue: Int,
        position: BoardPoint,
        borderingRegions: [Int]
    ) {
        self.id = id
        self.name = name
        self.drawValue = drawValue
        self.position = position
        self.borderingRegions = borderingRegions
    }
}

public struct LandscapeRegion: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: Int
    public let name: String
    public let landscape: LandscapeType
    public let center: BoardPoint
    /// Regions sharing a border edge (vertex-only contacts excluded).
    public let adjacentRegions: [Int]

    public init(
        id: Int,
        name: String,
        landscape: LandscapeType,
        center: BoardPoint,
        adjacentRegions: [Int]
    ) {
        self.id = id
        self.name = name
        self.landscape = landscape
        self.center = center
        self.adjacentRegions = adjacentRegions
    }
}

public struct OrangeRoadEdge: Codable, Equatable, Hashable, Sendable {
    public let from: MerchantNodeID
    public let to: MerchantNodeID
    public let isCoastalRoad: Bool

    public init(from: MerchantNodeID, to: MerchantNodeID, isCoastalRoad: Bool = false) {
        self.from = from
        self.to = to
        self.isCoastalRoad = isCoastalRoad
    }
}

public struct StartingPositions: Codable, Equatable, Hashable, Sendable {
    public let pilgrimCoastalNodeID: Int
    public let merchantNodeID: MerchantNodeID
    public let artistRegionID: Int

    public init(pilgrimCoastalNodeID: Int, merchantNodeID: MerchantNodeID, artistRegionID: Int) {
        self.pilgrimCoastalNodeID = pilgrimCoastalNodeID
        self.merchantNodeID = merchantNodeID
        self.artistRegionID = artistRegionID
    }
}

public struct BoardTopology: Codable, Equatable, Sendable {
    public static let referenceWidth: Double = 1200
    public static let referenceHeight: Double = 760

    public static let goldSlabPoints: [Int] = [5, 10, 18, 26, 35, 45]
    public static let artistSlotPoints: [Int] = [1, 3, 6, 10, 14, 18, 23, 28, 34, 40]
    public static let templeMax: Int = 9
    public static let gardenMax: Int = 6
    public static let standardWareCapacity: Int = 5
    public static let robustWareCapacity: Int = 6
    public static let coinsPerGoldSlab: Int = 10
    public static let totalGoldSlabsInBank: Int = 12

    public let coastalNodes: [CoastalNode]
    public let mountainTowns: [MountainTown]
    public let regions: [LandscapeRegion]
    public let orangeRoads: [OrangeRoadEdge]
    public let waveSlotPositions: [WaveTileKind: BoardPoint]
    public let compassPosition: BoardPoint
    public let purpleStart: StartingPositions
    public let greenStart: StartingPositions

    public init(
        coastalNodes: [CoastalNode],
        mountainTowns: [MountainTown],
        regions: [LandscapeRegion],
        orangeRoads: [OrangeRoadEdge],
        waveSlotPositions: [WaveTileKind: BoardPoint],
        compassPosition: BoardPoint,
        purpleStart: StartingPositions,
        greenStart: StartingPositions
    ) {
        self.coastalNodes = coastalNodes
        self.mountainTowns = mountainTowns
        self.regions = regions
        self.orangeRoads = orangeRoads
        self.waveSlotPositions = waveSlotPositions
        self.compassPosition = compassPosition
        self.purpleStart = purpleStart
        self.greenStart = greenStart
    }

    public func coastalNode(_ id: Int) -> CoastalNode {
        coastalNodes[id]
    }

    public func coastalNodeID(forCoastalTown townIndex: Int) -> Int {
        guard let node = coastalNodes.first(where: { $0.coastalTownIndex == townIndex }) else {
            preconditionFailure("Invalid coastal town index: \(townIndex)")
        }
        return node.id
    }

    public func mountainTown(_ id: Int) -> MountainTown {
        mountainTowns[id]
    }

    public func region(_ id: Int) -> LandscapeRegion {
        regions[id]
    }

    public func position(of merchantNode: MerchantNodeID) -> BoardPoint {
        switch merchantNode {
        case .coastalTown(let idx):
            return coastalNode(coastalNodeID(forCoastalTown: idx)).position
        case .mountainTown(let idx):
            return mountainTown(idx).position
        }
    }

    public func name(of merchantNode: MerchantNodeID) -> String {
        switch merchantNode {
        case .coastalTown(let idx):
            return coastalNode(coastalNodeID(forCoastalTown: idx)).name
        case .mountainTown(let idx):
            return mountainTown(idx).name
        }
    }

    public func borderingRegions(of merchantNode: MerchantNodeID) -> [Int] {
        switch merchantNode {
        case .coastalTown(let idx):
            return coastalNode(coastalNodeID(forCoastalTown: idx)).borderingRegions
        case .mountainTown(let idx):
            return mountainTown(idx).borderingRegions
        }
    }

    public func orangeNeighbors(of node: MerchantNodeID) -> [MerchantNodeID] {
        var result: [MerchantNodeID] = []
        for edge in orangeRoads {
            if edge.from == node {
                result.append(edge.to)
            } else if edge.to == node {
                result.append(edge.from)
            }
        }
        return result
    }

    public func nextClockwiseCoastalID(from id: Int) -> Int {
        (id + 1) % coastalNodes.count
    }

    public func startingPositions(for color: PlayerColor) -> StartingPositions {
        color == .purple ? purpleStart : greenStart
    }

    /// Canonical 180°-symmetric Twin Trails island board topology.
    public static let standard: BoardTopology = {
        let pt = BoardPoint.fromBoardPixels

        let coastalNodes: [CoastalNode] = [
            // Arc 0 (West Headland & Valley, bordering R0)
            CoastalNode(id: 0, kind: .temple, name: "West Torii Shrine", position: pt(176, 466), borderingRegions: [0]),
            CoastalNode(id: 1, kind: .garden, name: "Moss Lantern Garden", position: pt(118, 336), borderingRegions: [0]),
            CoastalNode(id: 2, kind: .coastalTown(townIndex: 0), name: "Kiri Harbor", position: pt(232, 238), borderingRegions: [0, 1]),

            // Arc 1 (NW Spit & Waterfall Foothills, bordering R1)
            CoastalNode(id: 3, kind: .seashore, name: "Misty Cove", position: pt(292, 134), borderingRegions: [1]),
            CoastalNode(id: 4, kind: .temple, name: "Cascade Shrine", position: pt(390, 174), borderingRegions: [1]),
            CoastalNode(id: 5, kind: .coastalTown(townIndex: 1), name: "Taki Port", position: pt(478, 96), borderingRegions: [1, 2]),

            // Arc 2 (North Glade & Bluff, bordering R2)
            CoastalNode(id: 6, kind: .garden, name: "Bamboo Stone Garden", position: pt(564, 152), borderingRegions: [2]),
            CoastalNode(id: 7, kind: .temple, name: "North Wind Temple", position: pt(652, 98), borderingRegions: [2]),
            CoastalNode(id: 8, kind: .coastalTown(townIndex: 2), name: "Takebayashi Bay", position: pt(738, 172), borderingRegions: [2, 3]),

            // Arc 3 (NE Sandbar & Onsen Hollow, bordering R3)
            CoastalNode(id: 9, kind: .seashore, name: "Silver Tide Shore", position: pt(830, 114), borderingRegions: [3]),
            CoastalNode(id: 10, kind: .hotSpring, name: "Moonlight Onsen", position: pt(914, 178), borderingRegions: [3]),
            CoastalNode(id: 11, kind: .coastalTown(townIndex: 3), name: "Tsuki Quay", position: pt(1004, 214), borderingRegions: [3, 4]),

            // Arc 4 (East Ridge & Cliff, bordering R4)
            CoastalNode(id: 12, kind: .temple, name: "Dawn Torii Shrine", position: pt(1024, 326), borderingRegions: [4]),
            CoastalNode(id: 13, kind: .garden, name: "Cedar Zen Garden", position: pt(1080, 444), borderingRegions: [4]),
            CoastalNode(id: 14, kind: .coastalTown(townIndex: 4), name: "Asahi Harbor", position: pt(960, 540), borderingRegions: [4, 5]),

            // Arc 5 (SE Point & Valley, bordering R5)
            CoastalNode(id: 15, kind: .seashore, name: "Amber Wave Shore", position: pt(908, 632), borderingRegions: [5]),
            CoastalNode(id: 16, kind: .temple, name: "Falls Sanctuary", position: pt(806, 594), borderingRegions: [5]),
            CoastalNode(id: 17, kind: .coastalTown(townIndex: 5), name: "Minato Cove", position: pt(726, 668), borderingRegions: [5, 6]),

            // Arc 6 (South Grove & Bluff, bordering R6)
            CoastalNode(id: 18, kind: .garden, name: "Koi Pond Garden", position: pt(638, 608), borderingRegions: [6]),
            CoastalNode(id: 19, kind: .temple, name: "South Pine Temple", position: pt(550, 662), borderingRegions: [6]),
            CoastalNode(id: 20, kind: .coastalTown(townIndex: 6), name: "Sasa Wharf", position: pt(468, 586), borderingRegions: [6, 7]),

            // Arc 7 (SW Peninsula & Maple Hollow, bordering R7)
            CoastalNode(id: 21, kind: .seashore, name: "Crescent Surf", position: pt(376, 650), borderingRegions: [7]),
            CoastalNode(id: 22, kind: .garden, name: "Evening Maple Garden", position: pt(294, 584), borderingRegions: [7]),
            CoastalNode(id: 23, kind: .coastalTown(townIndex: 7), name: "Yoru Landing", position: pt(202, 560), borderingRegions: [7, 0])
        ]

        let mountainTowns: [MountainTown] = [
            MountainTown(id: 0, name: "Nishi Ridge", drawValue: 2, position: pt(338, 408), borderingRegions: [0, 1, 7]),
            MountainTown(id: 1, name: "Kumo Pass", drawValue: 3, position: pt(508, 342), borderingRegions: [1, 2, 6, 7]),
            MountainTown(id: 2, name: "Sora Summit", drawValue: 4, position: pt(688, 428), borderingRegions: [2, 3, 5, 6]),
            MountainTown(id: 3, name: "Higashi Peak", drawValue: 3, position: pt(858, 368), borderingRegions: [3, 4, 5])
        ]

        let regions: [LandscapeRegion] = [
            LandscapeRegion(id: 0, name: "West Peaks", landscape: .mountain, center: pt(240, 396), adjacentRegions: [1, 7]),
            LandscapeRegion(id: 1, name: "Misty Falls", landscape: .waterfall, center: pt(390, 266), adjacentRegions: [0, 2, 7]),
            LandscapeRegion(id: 2, name: "North Grove", landscape: .bamboo, center: pt(600, 260), adjacentRegions: [1, 3, 6]),
            LandscapeRegion(id: 3, name: "Moonlit Terrace", landscape: .moon, center: pt(816, 276), adjacentRegions: [2, 4, 5]),
            LandscapeRegion(id: 4, name: "East Peaks", landscape: .mountain, center: pt(956, 386), adjacentRegions: [3, 5]),
            LandscapeRegion(id: 5, name: "Emerald Falls", landscape: .waterfall, center: pt(806, 512), adjacentRegions: [3, 4, 6]),
            LandscapeRegion(id: 6, name: "South Grove", landscape: .bamboo, center: pt(592, 510), adjacentRegions: [2, 5, 7]),
            LandscapeRegion(id: 7, name: "Crescent Valley", landscape: .moon, center: pt(372, 514), adjacentRegions: [0, 1, 6])
        ]

        let orangeRoads: [OrangeRoadEdge] = [
            // Interior mountain spine
            OrangeRoadEdge(from: .mountainTown(0), to: .mountainTown(1)),
            OrangeRoadEdge(from: .mountainTown(1), to: .mountainTown(2)),
            OrangeRoadEdge(from: .mountainTown(2), to: .mountainTown(3)),
            // Mountain-to-Coastal spokes
            OrangeRoadEdge(from: .coastalTown(0), to: .mountainTown(0)),
            OrangeRoadEdge(from: .coastalTown(7), to: .mountainTown(0)),
            OrangeRoadEdge(from: .coastalTown(1), to: .mountainTown(1)),
            OrangeRoadEdge(from: .coastalTown(6), to: .mountainTown(1)),
            OrangeRoadEdge(from: .coastalTown(2), to: .mountainTown(2)),
            OrangeRoadEdge(from: .coastalTown(5), to: .mountainTown(2)),
            OrangeRoadEdge(from: .coastalTown(3), to: .mountainTown(3)),
            OrangeRoadEdge(from: .coastalTown(4), to: .mountainTown(3)),
            // 4 Coastal orange trade roads (enabling pass-through of occupied Coastal Towns while leaving 4 arcs non-traversable)
            OrangeRoadEdge(from: .coastalTown(0), to: .coastalTown(1), isCoastalRoad: true),
            OrangeRoadEdge(from: .coastalTown(2), to: .coastalTown(3), isCoastalRoad: true),
            OrangeRoadEdge(from: .coastalTown(4), to: .coastalTown(5), isCoastalRoad: true),
            OrangeRoadEdge(from: .coastalTown(6), to: .coastalTown(7), isCoastalRoad: true)
        ]

        let waveSlotPositions: [WaveTileKind: BoardPoint] = [
            .pilgrim: pt(88, 120),
            .merchant: pt(1112, 120),
            .artist: pt(1112, 640)
        ]

        return BoardTopology(
            coastalNodes: coastalNodes,
            mountainTowns: mountainTowns,
            regions: regions,
            orangeRoads: orangeRoads,
            waveSlotPositions: waveSlotPositions,
            compassPosition: pt(88, 640),
            purpleStart: StartingPositions(pilgrimCoastalNodeID: 0, merchantNodeID: .mountainTown(0), artistRegionID: 0),
            greenStart: StartingPositions(pilgrimCoastalNodeID: 12, merchantNodeID: .mountainTown(3), artistRegionID: 4)
        )
    }()
}
