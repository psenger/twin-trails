import Foundation
import TwinTrailsEngine

/// Incoming NDJSON request for `TwinTrailsHeadless serve`.
public struct NDJSONRequest: Codable, Equatable, Sendable {
    public let command: String
    // Reset parameters
    public let seed: UInt64?
    public let waveTileMode: WaveTileMode?
    public let compassPlayer: PlayerColor?
    public let purpleName: String?
    public let greenName: String?
    public let purplePolicy: String?
    public let greenPolicy: String?
    public let logPath: String?
    // Step parameters
    public let actionIndex: Int?
    public let action: GameAction?

    public init(
        command: String,
        seed: UInt64? = nil,
        waveTileMode: WaveTileMode? = nil,
        compassPlayer: PlayerColor? = nil,
        purpleName: String? = nil,
        greenName: String? = nil,
        purplePolicy: String? = nil,
        greenPolicy: String? = nil,
        logPath: String? = nil,
        actionIndex: Int? = nil,
        action: GameAction? = nil
    ) {
        self.command = command
        self.seed = seed
        self.waveTileMode = waveTileMode
        self.compassPlayer = compassPlayer
        self.purpleName = purpleName
        self.greenName = greenName
        self.purplePolicy = purplePolicy
        self.greenPolicy = greenPolicy
        self.logPath = logPath
        self.actionIndex = actionIndex
        self.action = action
    }
}

/// Outgoing NDJSON response for `TwinTrailsHeadless serve`.
public struct NDJSONResponse: Codable, Equatable, Sendable {
    public let ok: Bool
    public let command: String
    public let errorCode: String?
    public let error: String?
    public let seed: UInt64?
    public let done: Bool?
    public let actingPlayer: PlayerColor?
    public let observation: PlayerObservation?
    public let legalActions: [GameAction]?
    public let scoreDeltaPurple: Int?
    public let scoreDeltaGreen: Int?
    public let events: [MatchLogRecord]?
    public let finalScoreSummary: FinalScoreSummary?
    public let quit: Bool?

    public static func success(
        command: String,
        seed: UInt64,
        result: HeadlessStepResult
    ) -> NDJSONResponse {
        NDJSONResponse(
            ok: true,
            command: command,
            errorCode: nil,
            error: nil,
            seed: seed,
            done: result.done,
            actingPlayer: result.actingPlayer,
            observation: result.observation,
            legalActions: result.legalActions,
            scoreDeltaPurple: result.scoreDeltaPurple,
            scoreDeltaGreen: result.scoreDeltaGreen,
            events: result.events,
            finalScoreSummary: result.finalScoreSummary,
            quit: nil
        )
    }

    public static func quitAck() -> NDJSONResponse {
        NDJSONResponse(
            ok: true,
            command: "quit",
            errorCode: nil,
            error: nil,
            seed: nil,
            done: nil,
            actingPlayer: nil,
            observation: nil,
            legalActions: nil,
            scoreDeltaPurple: nil,
            scoreDeltaGreen: nil,
            events: nil,
            finalScoreSummary: nil,
            quit: true
        )
    }

    public static func failure(command: String, errorCode: String, message: String) -> NDJSONResponse {
        NDJSONResponse(
            ok: false,
            command: command,
            errorCode: errorCode,
            error: message,
            seed: nil,
            done: nil,
            actingPlayer: nil,
            observation: nil,
            legalActions: nil,
            scoreDeltaPurple: nil,
            scoreDeltaGreen: nil,
            events: nil,
            finalScoreSummary: nil,
            quit: nil
        )
    }
}

/// Stateful NDJSON request processor powering `TwinTrailsHeadless serve`.
public struct NDJSONProtocolSession {
    public private(set) var environment: HeadlessEnvironment?
    private var logWriter: MatchLogWriter?

    public init() {
        self.environment = nil
        self.logWriter = nil
    }

    public mutating func handleLine(_ line: String) -> (response: NDJSONResponse, shouldQuit: Bool) {
        guard let data = line.data(using: .utf8) else {
            return (.failure(command: "unknown", errorCode: "invalid_utf8", message: "Input line is not valid UTF-8."), false)
        }

        let request: NDJSONRequest
        do {
            request = try JSONDecoder().decode(NDJSONRequest.self, from: data)
        } catch {
            return (.failure(command: "unknown", errorCode: "invalid_json", message: "Failed to decode NDJSON request: \(error.localizedDescription)"), false)
        }

        return handle(request)
    }

    public mutating func handle(_ request: NDJSONRequest) -> (response: NDJSONResponse, shouldQuit: Bool) {
        switch request.command {
        case "reset":
            do {
                try logWriter?.close()
                logWriter = nil
                if let path = request.logPath, !path.isEmpty {
                    logWriter = try MatchLogWriter(fileURL: URL(fileURLWithPath: path))
                }
                let config = MatchConfiguration(
                    purpleName: request.purpleName ?? "Purple",
                    greenName: request.greenName ?? "Green",
                    compassPlayer: request.compassPlayer ?? .purple,
                    waveTileMode: request.waveTileMode ?? .random,
                    seed: request.seed
                )
                let (env, initial) = try HeadlessEnvironment.start(
                    configuration: config,
                    purplePolicy: request.purplePolicy ?? "external",
                    greenPolicy: request.greenPolicy ?? "external",
                    logWriter: logWriter
                )
                self.environment = env
                return (.success(command: "reset", seed: env.seed, result: initial), false)
            } catch {
                return (.failure(command: "reset", errorCode: "reset_failed", message: error.localizedDescription), false)
            }

        case "step":
            guard var env = environment else {
                return (.failure(command: "step", errorCode: "no_active_match", message: "Send 'reset' before sending 'step'."), false)
            }
            do {
                let result: HeadlessStepResult
                if let idx = request.actionIndex {
                    result = try env.step(actionIndex: idx)
                } else if let action = request.action {
                    result = try env.step(action: action)
                } else {
                    return (.failure(command: "step", errorCode: "missing_action", message: "Step request requires either 'actionIndex' or 'action'."), false)
                }
                self.environment = env
                if result.done {
                    try? logWriter?.close()
                }
                return (.success(command: "step", seed: env.seed, result: result), false)
            } catch let envError as HeadlessEnvironmentError {
                let code: String
                switch envError {
                case .matchAlreadyFinished:
                    code = "match_finished"
                case .actionIndexOutOfRange:
                    code = "action_index_out_of_range"
                case .illegalAction:
                    code = "illegal_action"
                case .missingActorInNonTerminalPhase:
                    code = "invalid_state"
                }
                return (.failure(command: "step", errorCode: code, message: envError.localizedDescription), false)
            } catch {
                return (.failure(command: "step", errorCode: "step_failed", message: error.localizedDescription), false)
            }

        case "quit":
            try? logWriter?.close()
            logWriter = nil
            return (.quitAck(), true)

        default:
            return (.failure(command: request.command, errorCode: "unknown_command", message: "Unknown command '\(request.command)'. Expected 'reset', 'step', or 'quit'."), false)
        }
    }

    public static func encodeResponse(_ response: NDJSONResponse) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(response)
        guard let text = String(data: data, encoding: .utf8) else {
            throw MatchLogCodecError.invalidUTF8
        }
        return text
    }
}
