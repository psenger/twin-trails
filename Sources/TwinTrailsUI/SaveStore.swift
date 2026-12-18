import Foundation
import TwinTrailsEngine

public struct SaveStore: Sendable {
    public let baseDirectory: URL
    public let autosaveURL: URL
    public let savesDirectory: URL
    private let resumingMarkerURL: URL

    public init(directory: URL? = nil) {
        let baseDir: URL
        if let directory {
            baseDir = directory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            baseDir = appSupport.appendingPathComponent("TwinTrails", isDirectory: true)
        }
        self.baseDirectory = baseDir
        self.autosaveURL = baseDir.appendingPathComponent("autosave.twintrails.json")
        self.savesDirectory = baseDir.appendingPathComponent("saves", isDirectory: true)
        self.resumingMarkerURL = baseDir.appendingPathComponent("resuming")
    }

    public var hasAutosave: Bool {
        FileManager.default.fileExists(atPath: autosaveURL.path)
    }

    public var resumeWasInterrupted: Bool {
        FileManager.default.fileExists(atPath: resumingMarkerURL.path)
    }

    public func markResuming() throws {
        try FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        try Data().write(to: resumingMarkerURL, options: .atomic)
    }

    public func resumeSucceeded() {
        try? FileManager.default.removeItem(at: resumingMarkerURL)
    }

    /// Moves a crashed autosave aside so launch never gets stuck in a crash loop.
    @discardableResult
    public func setAsideCrashedAutosave() -> URL? {
        resumeSucceeded()
        guard hasAutosave else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let stamp = formatter.string(from: Date())
        var destination = baseDirectory.appendingPathComponent("autosave-crashed-\(stamp).twintrails.json")
        var n = 2
        while FileManager.default.fileExists(atPath: destination.path) {
            destination = baseDirectory.appendingPathComponent("autosave-crashed-\(stamp)-\(n).twintrails.json")
            n += 1
        }
        do {
            try FileManager.default.moveItem(at: autosaveURL, to: destination)
            return destination
        } catch {
            return nil
        }
    }

    public func saveAutosave(_ history: MatchHistory) throws {
        try save(history, to: autosaveURL)
    }

    public func loadAutosave() throws -> MatchHistory {
        try load(from: autosaveURL)
    }

    public func clearAutosave() {
        try? FileManager.default.removeItem(at: autosaveURL)
    }

    public func save(_ history: MatchHistory, to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try history.encodeJSON()
        try data.write(to: url, options: .atomic)
    }

    public func load(from url: URL) throws -> MatchHistory {
        let data = try Data(contentsOf: url)
        return try MatchHistory.decodeJSON(data)
    }
}
