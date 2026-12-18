import Foundation
import TwinTrailsEngine

public enum SaveLimit {
    public static let maxSaves = 5
    public static let maxNameLength = 30

    /// Trims surrounding whitespace and caps length at `maxNameLength`.
    public static func clipped(_ name: String) -> String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
    }
}

public enum SaveSlotError: LocalizedError, Equatable, Sendable {
    case blankName
    case full
    case notFound
    case noGame

    public var errorDescription: String? {
        switch self {
        case .blankName:
            return "Please enter a name for the saved game."
        case .full:
            return "All \(SaveLimit.maxSaves) save slots are full. Replace or delete one first."
        case .notFound:
            return "That saved game could not be found."
        case .noGame:
            return "There is no active game to save."
        }
    }
}

public struct SavedGameSummary: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var savedAt: Date
    public var turnNumber: Int
    public var purpleName: String
    public var purpleVP: Int
    public var greenName: String
    public var greenVP: Int

    public init(
        id: UUID,
        name: String,
        savedAt: Date,
        turnNumber: Int,
        purpleName: String,
        purpleVP: Int,
        greenName: String,
        greenVP: Int
    ) {
        self.id = id
        self.name = name
        self.savedAt = savedAt
        self.turnNumber = turnNumber
        self.purpleName = purpleName
        self.purpleVP = purpleVP
        self.greenName = greenName
        self.greenVP = greenVP
    }
}

public struct SavedGame: Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var savedAt: Date
    public var history: MatchHistory

    public init(id: UUID, name: String, savedAt: Date, history: MatchHistory) {
        self.id = id
        self.name = name
        self.savedAt = savedAt
        self.history = history
    }

    public var summary: SavedGameSummary {
        let state = history.current
        return SavedGameSummary(
            id: id,
            name: name,
            savedAt: savedAt,
            turnNumber: state.turnNumber,
            purpleName: state.configuration.purpleName,
            purpleVP: state.purple.scoreBreakdown.total,
            greenName: state.configuration.greenName,
            greenVP: state.green.scoreBreakdown.total
        )
    }
}

/// Named save slots (up to `SaveLimit.maxSaves`). Separate from `SaveStore`'s automatic save,
/// which does not count toward the limit.
public protocol SaveSlots: AnyObject {
    /// Newest first. Unreadable files are skipped so they cannot break the list.
    func list() -> [SavedGameSummary]
    func load(id: UUID) throws -> SavedGame
    /// Stores the game under its id, overwriting any existing save with that id.
    func put(_ game: SavedGame) throws
    func remove(id: UUID) throws
}

public extension SaveSlots {
    /// Saves under `name`, overwriting `replacing` when provided. Never auto-deletes to make room.
    @discardableResult
    func write(
        name: String,
        history: MatchHistory,
        replacing: UUID? = nil,
        now: Date = .now
    ) throws -> SavedGameSummary {
        let clean = SaveLimit.clipped(name)
        guard !clean.isEmpty else { throw SaveSlotError.blankName }
        let existing = list()
        if let replacing {
            guard existing.contains(where: { $0.id == replacing }) else { throw SaveSlotError.notFound }
        } else if existing.count >= SaveLimit.maxSaves {
            throw SaveSlotError.full
        }
        let game = SavedGame(id: replacing ?? UUID(), name: clean, savedAt: now, history: history)
        try put(game)
        return game.summary
    }
}

public final class InMemorySaveSlots: SaveSlots {
    private var games: [UUID: SavedGame] = [:]

    public init() {}

    public func list() -> [SavedGameSummary] {
        games.values.map(\.summary).sorted { $0.savedAt > $1.savedAt }
    }

    public func load(id: UUID) throws -> SavedGame {
        guard let game = games[id] else { throw SaveSlotError.notFound }
        return game
    }

    public func put(_ game: SavedGame) throws {
        games[game.id] = game
    }

    public func remove(id: UUID) throws {
        games[id] = nil
    }
}

/// One JSON file per named save (`<uuid>.json`) inside the app's saves directory.
public final class FileSaveSlots: SaveSlots {
    private let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    private func fileURL(for id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString).json")
    }

    public func list() -> [SavedGameSummary] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return files
            .filter { $0.pathExtension == "json" }
            .compactMap { url -> SavedGameSummary? in
                guard let data = try? Data(contentsOf: url),
                      let game = try? decoder.decode(SavedGame.self, from: data) else {
                    return nil
                }
                return game.summary
            }
            .sorted { $0.savedAt > $1.savedAt }
    }

    public func load(id: UUID) throws -> SavedGame {
        let url = fileURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw SaveSlotError.notFound
        }
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var game = try decoder.decode(SavedGame.self, from: data)
        game.history.refreshStandardTopology()
        return game
    }

    public func put(_ game: SavedGame) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(game)
        try data.write(to: fileURL(for: game.id), options: .atomic)
    }

    public func remove(id: UUID) throws {
        let url = fileURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }
}
