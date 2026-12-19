import Foundation

/// AI seam: controllers inspect GameState + legal actions and return a chosen GameAction.
public enum PlayerControllerKind: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case human
    case ai

    public var displayName: String {
        switch self {
        case .human: return "Human"
        case .ai: return "AI"
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "human":
            self = .human
        case "ai", "heuristicAI":
            self = .ai
        default:
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown PlayerControllerKind value: \(raw)"
            )
        }
    }
}

public protocol PlayerController: Sendable {
    var kind: PlayerControllerKind { get }
    func chooseAction(in state: GameState, legalActions: [GameAction]) async -> GameAction
}

/// Immutable snapshot-based Undo/Redo stack + lossless Codable JSON persistence for Save/Resume.
public struct MatchHistory: Codable, Equatable, Sendable {
    public private(set) var current: GameState
    public private(set) var undoStack: [GameState]
    public private(set) var redoStack: [GameState]

    public init(initialState: GameState, undoStack: [GameState] = [], redoStack: [GameState] = []) {
        self.current = initialState
        self.undoStack = undoStack
        self.redoStack = redoStack
    }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    public mutating func apply(_ action: GameAction) throws -> GameState {
        let next = try GameReducer.apply(action, to: current)
        undoStack.append(current)
        current = next
        redoStack.removeAll()
        return next
    }

    @discardableResult
    public mutating func undo() -> GameState? {
        guard let previous = undoStack.popLast() else { return nil }
        redoStack.append(current)
        current = previous
        return current
    }

    @discardableResult
    public mutating func redo() -> GameState? {
        guard let restored = redoStack.popLast() else { return nil }
        undoStack.append(current)
        current = restored
        return current
    }

    public func encodeJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    public mutating func refreshStandardTopology() {
        // Always refresh standard 24-node board coordinates to stay aligned with current board artwork.
        func refreshTopology(_ state: inout GameState) {
            if state.topology.coastalNodes.count == BoardTopology.standard.coastalNodes.count &&
               state.topology.mountainTowns.count == BoardTopology.standard.mountainTowns.count &&
               state.topology.regions.count == BoardTopology.standard.regions.count {
                state.topology = .standard
            }
        }
        refreshTopology(&current)
        for i in undoStack.indices { refreshTopology(&undoStack[i]) }
        for i in redoStack.indices { refreshTopology(&redoStack[i]) }
    }

    public static func decodeJSON(_ data: Data) throws -> MatchHistory {
        var decoded = try JSONDecoder().decode(MatchHistory.self, from: data)
        decoded.refreshStandardTopology()
        return decoded
    }
}
