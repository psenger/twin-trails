import Foundation
import TwinTrailsEngine

public enum MatchLogSchema {
    public static let currentVersion: Int = 1
}

/// Line 0 of every JSONL match log file.
public struct MatchLogHeader: Codable, Equatable, Sendable {
    public let type: String
    public let schemaVersion: Int
    public let seed: UInt64
    public let configuration: MatchConfiguration
    public let purplePolicy: String
    public let greenPolicy: String

    public init(
        schemaVersion: Int = MatchLogSchema.currentVersion,
        seed: UInt64,
        configuration: MatchConfiguration,
        purplePolicy: String,
        greenPolicy: String
    ) {
        self.type = "matchHeader"
        self.schemaVersion = schemaVersion
        self.seed = seed
        self.configuration = configuration
        self.purplePolicy = purplePolicy
        self.greenPolicy = greenPolicy
    }
}

/// One raw `GamePhase` transition recorded verbatim in the JSONL match log.
public struct MatchLogRecord: Codable, Equatable, Sendable {
    public let type: String
    public let stepIndex: Int
    public let turn: Int
    public let pickIndex: Int
    public let phaseBefore: GamePhase
    public let actor: PlayerColor
    public let wasForced: Bool
    public let action: GameAction
    public let scoreDeltaPurple: Int
    public let scoreDeltaGreen: Int
    public let phaseAfter: GamePhase
    public let explanation: String

    public init(
        stepIndex: Int,
        turn: Int,
        pickIndex: Int,
        phaseBefore: GamePhase,
        actor: PlayerColor,
        wasForced: Bool,
        action: GameAction,
        scoreDeltaPurple: Int,
        scoreDeltaGreen: Int,
        phaseAfter: GamePhase,
        explanation: String
    ) {
        self.type = "step"
        self.stepIndex = stepIndex
        self.turn = turn
        self.pickIndex = pickIndex
        self.phaseBefore = phaseBefore
        self.actor = actor
        self.wasForced = wasForced
        self.action = action
        self.scoreDeltaPurple = scoreDeltaPurple
        self.scoreDeltaGreen = scoreDeltaGreen
        self.phaseAfter = phaseAfter
        self.explanation = explanation
    }
}

/// Final line of a completed JSONL match log file.
public struct MatchLogFooter: Codable, Equatable, Sendable {
    public let type: String
    public let totalSteps: Int
    public let totalTurns: Int
    public let endgameTriggerReason: String?
    public let finalScoreSummary: FinalScoreSummary

    public init(
        totalSteps: Int,
        totalTurns: Int,
        endgameTriggerReason: String?,
        finalScoreSummary: FinalScoreSummary
    ) {
        self.type = "matchFooter"
        self.totalSteps = totalSteps
        self.totalTurns = totalTurns
        self.endgameTriggerReason = endgameTriggerReason
        self.finalScoreSummary = finalScoreSummary
    }
}

/// Tagged union representing any single line of a Twin Trails JSONL match log.
public enum MatchLogLine: Equatable, Sendable {
    case header(MatchLogHeader)
    case step(MatchLogRecord)
    case footer(MatchLogFooter)
}

public enum MatchLogCodecError: Error, LocalizedError, Equatable, Sendable {
    case invalidUTF8
    case unknownRecordType(String)
    case missingRecordType

    public var errorDescription: String? {
        switch self {
        case .invalidUTF8:
            return "Match log line is not valid UTF-8."
        case .unknownRecordType(let type):
            return "Unknown match log record type: \(type)."
        case .missingRecordType:
            return "Match log line is missing required 'type' field."
        }
    }
}

public enum MatchLogCodec {
    private struct TypeEnvelope: Decodable {
        let type: String?
    }

    public static func encodeLine(_ line: MatchLogLine) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data: Data
        switch line {
        case .header(let header):
            data = try encoder.encode(header)
        case .step(let record):
            data = try encoder.encode(record)
        case .footer(let footer):
            data = try encoder.encode(footer)
        }
        guard let str = String(data: data, encoding: .utf8) else {
            throw MatchLogCodecError.invalidUTF8
        }
        return str
    }

    public static func decodeLine(_ text: String) throws -> MatchLogLine {
        guard let data = text.data(using: .utf8) else {
            throw MatchLogCodecError.invalidUTF8
        }
        let decoder = JSONDecoder()
        let envelope = try decoder.decode(TypeEnvelope.self, from: data)
        guard let recordType = envelope.type else {
            throw MatchLogCodecError.missingRecordType
        }
        switch recordType {
        case "matchHeader":
            return .header(try decoder.decode(MatchLogHeader.self, from: data))
        case "step":
            return .step(try decoder.decode(MatchLogRecord.self, from: data))
        case "matchFooter":
            return .footer(try decoder.decode(MatchLogFooter.self, from: data))
        default:
            throw MatchLogCodecError.unknownRecordType(recordType)
        }
    }
}

/// Writes structured JSONL match log records either to a file URL or an in-memory buffer.
public final class MatchLogWriter {
    public let fileURL: URL?
    private var fileHandle: FileHandle?
    public private(set) var lines: [String] = []

    /// Creates an in-memory JSONL writer.
    public init() {
        self.fileURL = nil
        self.fileHandle = nil
    }

    /// Creates a file-backed JSONL writer, creating parent directories and truncating any existing file.
    public init(fileURL: URL) throws {
        self.fileURL = fileURL
        let fm = FileManager.default
        let parent = fileURL.deletingLastPathComponent()
        try fm.createDirectory(at: parent, withIntermediateDirectories: true)
        fm.createFile(atPath: fileURL.path, contents: nil)
        self.fileHandle = try FileHandle(forWritingTo: fileURL)
    }

    deinit {
        try? fileHandle?.close()
    }

    public func writeHeader(_ header: MatchLogHeader) throws {
        try writeLine(.header(header))
    }

    public func writeStep(_ record: MatchLogRecord) throws {
        try writeLine(.step(record))
    }

    public func writeFooter(_ footer: MatchLogFooter) throws {
        try writeLine(.footer(footer))
    }

    public func writeLine(_ line: MatchLogLine) throws {
        let json = try MatchLogCodec.encodeLine(line)
        lines.append(json)
        if let handle = fileHandle {
            if let data = (json + "\n").data(using: .utf8) {
                try handle.write(contentsOf: data)
            }
        }
    }

    public func flush() throws {
        try fileHandle?.synchronize()
    }

    public func close() throws {
        try fileHandle?.synchronize()
        try fileHandle?.close()
        fileHandle = nil
    }

    public var jsonlString: String {
        lines.joined(separator: "\n") + (lines.isEmpty ? "" : "\n")
    }
}
