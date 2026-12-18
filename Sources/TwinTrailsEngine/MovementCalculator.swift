import Foundation

public struct PilgrimMoveResult: Equatable, Sendable {
    public let path: [Int]
    public let destination: Int
    public let skippedOccupiedSpaces: Int
}

public enum MovementCalculator {
    public static func effectivePilgrimSteps(for color: PlayerColor, dieValue: Int, in state: GameState) -> Int {
        if state.hasWavePower(.tranquilPilgrim, for: color) {
            return max(1, dieValue - 1)
        }
        if state.hasWavePower(.hastyPilgrim, for: color) {
            return dieValue + 1
        }
        return dieValue
    }

    public static func pilgrimMove(for color: PlayerColor, dieValue: Int, in state: GameState) -> PilgrimMoveResult {
        let start = state.player(color).pilgrimNodeID
        let steps = effectivePilgrimSteps(for: color, dieValue: dieValue, in: state)
        var path: [Int] = [start]
        var current = start

        for _ in 0..<steps {
            current = state.topology.nextClockwiseCoastalID(from: current)
            path.append(current)
        }

        // If landing space is occupied by any other meeple, advance clockwise to next unoccupied space.
        var skipped = 0
        while current != start && state.isCoastalNodeOccupied(current) {
            current = state.topology.nextClockwiseCoastalID(from: current)
            path.append(current)
            skipped += 1
            if skipped > state.topology.coastalNodes.count {
                break
            }
        }

        return PilgrimMoveResult(path: path, destination: current, skippedOccupiedSpaces: skipped)
    }

    public static func merchantPaths(for color: PlayerColor, dieValue: Int, in state: GameState) -> [[MerchantNodeID]] {
        let start = state.player(color).merchantNodeID
        var results: [[MerchantNodeID]] = []

        func dfs(current: MerchantNodeID, path: [MerchantNodeID], visited: Set<MerchantNodeID>, remaining: Int) {
            if remaining == 0 {
                switch current {
                case .mountainTown:
                    results.append(path)
                case .coastalTown(let townIndex):
                    if !state.isCoastalTownOccupied(townIndex) {
                        results.append(path)
                    }
                }
                return
            }

            for next in state.topology.orangeNeighbors(of: current) where !visited.contains(next) {
                var nextVisited = visited
                nextVisited.insert(next)
                dfs(current: next, path: path + [next], visited: nextVisited, remaining: remaining - 1)
            }
        }

        dfs(current: start, path: [start], visited: [start], remaining: dieValue)
        return results
    }

    public static func artistPaths(for color: PlayerColor, dieValue: Int, in state: GameState) -> [[Int]] {
        let start = state.player(color).artistRegionID
        var results: [[Int]] = []

        func dfs(current: Int, path: [Int], visited: Set<Int>, remaining: Int) {
            if remaining == 0 {
                results.append(path)
                return
            }

            for next in state.topology.region(current).adjacentRegions where !visited.contains(next) {
                var nextVisited = visited
                nextVisited.insert(next)
                dfs(current: next, path: path + [next], visited: nextVisited, remaining: remaining - 1)
            }
        }

        dfs(current: start, path: [start], visited: [start], remaining: dieValue)
        return results
    }

    public static func artistPaintFlipCount(for color: PlayerColor, inRegion regionID: Int, state: GameState) -> Int {
        var count = 0
        let opponent = state.player(color.opponent)
        if opponent.artistRegionID == regionID {
            count += 1
        }
        for p in [state.purple, state.green] {
            if state.topology.borderingRegions(of: p.merchantNodeID).contains(regionID) {
                count += 1
            }
            if state.topology.coastalNode(p.pilgrimNodeID).borderingRegions.contains(regionID) {
                count += 1
            }
        }
        if state.hasWavePower(.proficientArtist, for: color) {
            count += 1
        }
        let remainingFaceDown = state.player(color).faceDownPaintingIndices.count
        return min(count, remainingFaceDown)
    }

    public static func maxArtistGiftCount(for color: PlayerColor, visitedPath: [Int], state: GameState) -> Int {
        let player = state.player(color)
        guard let firstFaceUp = player.firstFaceUpPaintingIndex else {
            return 0
        }

        let isInspired = state.hasWavePower(.inspiredArtist, for: color)
        let eligibleRegions: [Int] = isInspired ? visitedPath : (visitedPath.last.map { [$0] } ?? [])
        var availableLandscapes: [LandscapeType] = eligibleRegions.map { state.topology.region($0).landscape }

        var gifted = 0
        var index = firstFaceUp
        while index < player.paintingTiles.count && player.paintingTiles[index].state == .faceUp {
            let needed = player.paintingTiles[index].landscape
            if let matchIdx = availableLandscapes.firstIndex(of: needed) {
                availableLandscapes.remove(at: matchIdx)
                gifted += 1
                index += 1
                if !isInspired {
                    break
                }
            } else {
                break
            }
        }
        return gifted
    }
}
