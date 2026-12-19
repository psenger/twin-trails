import Foundation
import TwinTrailsEngine

public enum HeadlessEnvironmentError: Error, LocalizedError, Equatable, Sendable {
    case matchAlreadyFinished
    case actionIndexOutOfRange(index: Int, legalCount: Int)
    case illegalAction(action: GameAction, legalCount: Int)
    case missingActorInNonTerminalPhase(GamePhase)

    public var errorDescription: String? {
        switch self {
        case .matchAlreadyFinished:
            return "Cannot step a match that has already reached game over."
        case .actionIndexOutOfRange(let index, let count):
            return "Action index \(index) is out of range (legal actions: 0..<\(count))."
        case .illegalAction(let action, let count):
            return "Action \(action) is not in the current list of \(count) legal actions."
        case .missingActorInNonTerminalPhase(let phase):
            return "Non-terminal phase \(phase) has no acting player."
        }
    }
}

/// Snapshot returned after `reset` or `step` in `HeadlessEnvironment`.
public struct HeadlessStepResult: Codable, Equatable, Sendable {
    public let done: Bool
    public let actingPlayer: PlayerColor?
    public let observation: PlayerObservation
    public let legalActions: [GameAction]
    public let scoreDeltaPurple: Int
    public let scoreDeltaGreen: Int
    public let events: [MatchLogRecord]
    public let finalScoreSummary: FinalScoreSummary?

    public init(
        done: Bool,
        actingPlayer: PlayerColor?,
        observation: PlayerObservation,
        legalActions: [GameAction],
        scoreDeltaPurple: Int,
        scoreDeltaGreen: Int,
        events: [MatchLogRecord],
        finalScoreSummary: FinalScoreSummary?
    ) {
        self.done = done
        self.actingPlayer = actingPlayer
        self.observation = observation
        self.legalActions = legalActions
        self.scoreDeltaPurple = scoreDeltaPurple
        self.scoreDeltaGreen = scoreDeltaGreen
        self.events = events
        self.finalScoreSummary = finalScoreSummary
    }
}

/// Shared headless environment used by `TwinTrailsHeadless` and `TwinTrailsTrainer`.
/// Automatically steps forced single-action phases (`.awaitingRoll` and single-destination `.awaitingDestination`)
/// while recording every raw `GamePhase` transition verbatim in the match log.
public struct HeadlessEnvironment {
    public private(set) var state: GameState
    public private(set) var seed: UInt64
    public private(set) var header: MatchLogHeader
    public private(set) var records: [MatchLogRecord]
    public private(set) var footer: MatchLogFooter?
    public private(set) var initialEvents: [MatchLogRecord]
    private var logWriter: MatchLogWriter?

    public init(
        configuration: MatchConfiguration = MatchConfiguration(),
        topology: BoardTopology = .standard,
        purplePolicy: String = "external",
        greenPolicy: String = "external",
        logWriter: MatchLogWriter? = nil
    ) throws {
        let resolvedSeed = configuration.seed ?? UInt64.random(in: 1...UInt64.max)
        var resolvedConfig = configuration
        resolvedConfig.seed = resolvedSeed

        let initialState = GameState.newMatch(configuration: resolvedConfig, topology: topology)
        let matchHeader = MatchLogHeader(
            seed: resolvedSeed,
            configuration: resolvedConfig,
            purplePolicy: purplePolicy,
            greenPolicy: greenPolicy
        )

        self.state = initialState
        self.seed = resolvedSeed
        self.header = matchHeader
        self.records = []
        self.footer = nil
        self.initialEvents = []
        self.logWriter = logWriter

        try self.logWriter?.writeHeader(matchHeader)
        let autoEvents = try self.advanceForcedPhases()
        self.initialEvents = autoEvents
        if case .gameOver(let summary) = self.state.phase {
            try self.finalizeFooter(summary: summary)
        }
    }

    /// Convenience factory returning both the initialized environment and its initial `HeadlessStepResult`.
    public static func start(
        configuration: MatchConfiguration = MatchConfiguration(),
        topology: BoardTopology = .standard,
        purplePolicy: String = "external",
        greenPolicy: String = "external",
        logWriter: MatchLogWriter? = nil
    ) throws -> (environment: HeadlessEnvironment, initialResult: HeadlessStepResult) {
        let env = try HeadlessEnvironment(
            configuration: configuration,
            topology: topology,
            purplePolicy: purplePolicy,
            greenPolicy: greenPolicy,
            logWriter: logWriter
        )
        let result = env.makeStepResult(
            scoreDeltaPurple: env.initialEvents.reduce(0) { $0 + $1.scoreDeltaPurple },
            scoreDeltaGreen: env.initialEvents.reduce(0) { $0 + $1.scoreDeltaGreen },
            events: env.initialEvents
        )
        return (env, result)
    }

    public var isDone: Bool {
        if case .gameOver = state.phase { return true }
        return false
    }

    public var legalActions: [GameAction] {
        LegalActionGenerator.legalActions(in: state)
    }

    public var finalScoreSummary: FinalScoreSummary? {
        if case .gameOver(let summary) = state.phase { return summary }
        return nil
    }

    public func currentObservation(for perspective: PlayerColor? = nil) -> PlayerObservation {
        ObservationEncoder.observe(state: state, for: perspective)
    }

    /// Returns true if the current phase is a forced single-action phase that should be auto-stepped.
    public static func isForcedSingleActionPhase(_ state: GameState, legalActions: [GameAction]) -> Bool {
        guard legalActions.count == 1 else { return false }
        switch state.phase {
        case .awaitingRoll:
            return true
        case .awaitingDestination:
            return true
        default:
            return false
        }
    }

    /// Applies a legal action by its index in `legalActions`, then auto-steps any trailing forced single-action phases.
    @discardableResult
    public mutating func step(actionIndex: Int) throws -> HeadlessStepResult {
        guard !isDone else {
            throw HeadlessEnvironmentError.matchAlreadyFinished
        }
        let legal = legalActions
        guard actionIndex >= 0 && actionIndex < legal.count else {
            throw HeadlessEnvironmentError.actionIndexOutOfRange(index: actionIndex, legalCount: legal.count)
        }
        return try step(action: legal[actionIndex])
    }

    /// Applies a legal `GameAction`, then auto-steps any trailing forced single-action phases.
    @discardableResult
    public mutating func step(action: GameAction) throws -> HeadlessStepResult {
        guard !isDone else {
            throw HeadlessEnvironmentError.matchAlreadyFinished
        }
        let legal = legalActions
        guard legal.contains(action) else {
            throw HeadlessEnvironmentError.illegalAction(action: action, legalCount: legal.count)
        }

        var stepEvents: [MatchLogRecord] = []
        let chosenRecord = try applySingleRawAction(action, wasForced: false)
        stepEvents.append(chosenRecord)

        let autoEvents = try advanceForcedPhases()
        stepEvents.append(contentsOf: autoEvents)

        if case .gameOver(let summary) = state.phase, footer == nil {
            try finalizeFooter(summary: summary)
        }

        let deltaPurple = stepEvents.reduce(0) { $0 + $1.scoreDeltaPurple }
        let deltaGreen = stepEvents.reduce(0) { $0 + $1.scoreDeltaGreen }
        return makeStepResult(
            scoreDeltaPurple: deltaPurple,
            scoreDeltaGreen: deltaGreen,
            events: stepEvents
        )
    }

    private mutating func advanceForcedPhases() throws -> [MatchLogRecord] {
        var forcedRecords: [MatchLogRecord] = []
        while !isDone {
            let legal = LegalActionGenerator.legalActions(in: state)
            guard Self.isForcedSingleActionPhase(state, legalActions: legal),
                  let forcedAction = legal.first else {
                break
            }
            let record = try applySingleRawAction(forcedAction, wasForced: true)
            forcedRecords.append(record)
        }
        return forcedRecords
    }

    private mutating func applySingleRawAction(_ action: GameAction, wasForced: Bool) throws -> MatchLogRecord {
        guard let actor = state.currentActor else {
            throw HeadlessEnvironmentError.missingActorInNonTerminalPhase(state.phase)
        }

        let stateBefore = state
        let purpleBefore = stateBefore.purple.scoreBreakdown.total
        let greenBefore = stateBefore.green.scoreBreakdown.total
        let logCountBefore = stateBefore.moveLog.count

        let nextState = try GameReducer.apply(action, to: stateBefore)
        state = nextState

        let purpleAfter = nextState.purple.scoreBreakdown.total
        let greenAfter = nextState.green.scoreBreakdown.total

        let newEntries = nextState.moveLog.dropFirst(logCountBefore).map(\.summary)
        let explanation = newEntries.isEmpty ? String(describing: action) : newEntries.joined(separator: " ")

        let record = MatchLogRecord(
            stepIndex: records.count,
            turn: stateBefore.turnNumber,
            pickIndex: stateBefore.currentPickIndex,
            phaseBefore: stateBefore.phase,
            actor: actor,
            wasForced: wasForced,
            action: action,
            scoreDeltaPurple: purpleAfter - purpleBefore,
            scoreDeltaGreen: greenAfter - greenBefore,
            phaseAfter: nextState.phase,
            explanation: explanation
        )
        records.append(record)
        try logWriter?.writeStep(record)
        return record
    }

    private mutating func finalizeFooter(summary: FinalScoreSummary) throws {
        let matchFooter = MatchLogFooter(
            totalSteps: records.count,
            totalTurns: state.turnNumber,
            endgameTriggerReason: state.endgameTriggerReason,
            finalScoreSummary: summary
        )
        self.footer = matchFooter
        try logWriter?.writeFooter(matchFooter)
        try logWriter?.flush()
    }

    private func makeStepResult(
        scoreDeltaPurple: Int,
        scoreDeltaGreen: Int,
        events: [MatchLogRecord]
    ) -> HeadlessStepResult {
        HeadlessStepResult(
            done: isDone,
            actingPlayer: state.currentActor,
            observation: currentObservation(),
            legalActions: legalActions,
            scoreDeltaPurple: scoreDeltaPurple,
            scoreDeltaGreen: scoreDeltaGreen,
            events: events,
            finalScoreSummary: finalScoreSummary
        )
    }
}
