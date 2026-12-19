import Foundation
import TwinTrailsEngine

public enum MatchVerificationFailure: Error, LocalizedError, Equatable, Sendable {
    case emptyLog
    case malformedLine(lineNumber: Int, detail: String)
    case missingHeader
    case unsupportedSchemaVersion(Int)
    case seedMismatch(headerSeed: UInt64, configSeed: UInt64)
    case unexpectedRecordAfterFooter(lineNumber: Int)
    case duplicateHeader(lineNumber: Int)
    case stepIndexMismatch(lineNumber: Int, expected: Int, actual: Int)
    case metadataMismatch(stepIndex: Int, lineNumber: Int, detail: String)
    case illegalAction(stepIndex: Int, lineNumber: Int, phase: GamePhase, action: GameAction, legalActions: [GameAction])
    case reducerFailure(stepIndex: Int, lineNumber: Int, detail: String)
    case phaseAfterMismatch(stepIndex: Int, lineNumber: Int, logged: GamePhase, replayed: GamePhase)
    case scoreDeltaMismatch(stepIndex: Int, lineNumber: Int, detail: String)
    case missingFooter
    case matchDidNotReachGameOver(finalPhase: GamePhase)
    case footerSummaryCountMismatch(detail: String)
    case finalScoreMismatch(logged: FinalScoreSummary, replayed: FinalScoreSummary)

    public var errorDescription: String? {
        switch self {
        case .emptyLog:
            return "Match log is empty."
        case .malformedLine(let line, let detail):
            return "Malformed JSONL on line \(line): \(detail)"
        case .missingHeader:
            return "Line 1 must be a matchHeader record."
        case .unsupportedSchemaVersion(let version):
            return "Unsupported match log schemaVersion \(version)."
        case .seedMismatch(let headerSeed, let configSeed):
            return "Header seed (\(headerSeed)) does not match configuration seed (\(configSeed))."
        case .unexpectedRecordAfterFooter(let line):
            return "Unexpected record after matchFooter on line \(line)."
        case .duplicateHeader(let line):
            return "Duplicate matchHeader on line \(line)."
        case .stepIndexMismatch(let line, let expected, let actual):
            return "Step index mismatch on line \(line): expected \(expected), got \(actual)."
        case .metadataMismatch(let step, let line, let detail):
            return "Metadata mismatch at step \(step) (line \(line)): \(detail)"
        case .illegalAction(let step, let line, let phase, let action, let legal):
            return "Illegal action at step \(step) (line \(line)): \(action) is not legal in phase \(phase) (legal count: \(legal.count))."
        case .reducerFailure(let step, let line, let detail):
            return "GameReducer rejected action at step \(step) (line \(line)): \(detail)"
        case .phaseAfterMismatch(let step, let line, let logged, let replayed):
            return "Phase mismatch after step \(step) (line \(line)): logged \(logged), replayed \(replayed)."
        case .scoreDeltaMismatch(let step, let line, let detail):
            return "Score delta mismatch at step \(step) (line \(line)): \(detail)"
        case .missingFooter:
            return "Match log ended without a matchFooter record."
        case .matchDidNotReachGameOver(let finalPhase):
            return "Replayed match did not reach gameOver (final phase: \(finalPhase))."
        case .footerSummaryCountMismatch(let detail):
            return "Footer summary mismatch: \(detail)"
        case .finalScoreMismatch(let logged, let replayed):
            return "FinalScoreSummary mismatch: logged winner=\(String(describing: logged.winner)) (P=\(logged.purple.total), G=\(logged.green.total)), replayed winner=\(String(describing: replayed.winner)) (P=\(replayed.purple.total), G=\(replayed.green.total))."
        }
    }
}

public struct MatchVerificationReport: Equatable, Sendable {
    public let isValid: Bool
    public let header: MatchLogHeader?
    public let totalStepsReplayed: Int
    public let replayedSummary: FinalScoreSummary?
    public let failure: MatchVerificationFailure?

    public init(
        isValid: Bool,
        header: MatchLogHeader?,
        totalStepsReplayed: Int,
        replayedSummary: FinalScoreSummary?,
        failure: MatchVerificationFailure?
    ) {
        self.isValid = isValid
        self.header = header
        self.totalStepsReplayed = totalStepsReplayed
        self.replayedSummary = replayedSummary
        self.failure = failure
    }
}

/// Independently replays JSONL match logs from their logged seed through `LegalActionGenerator` and `GameReducer`.
public enum MatchLogVerifier {
    public static func verify(fileURL: URL, topology: BoardTopology = .standard) throws -> MatchVerificationReport {
        let content = try String(contentsOf: fileURL, encoding: .utf8)
        return verify(jsonl: content, topology: topology)
    }

    public static func verify(jsonl: String, topology: BoardTopology = .standard) -> MatchVerificationReport {
        let lines = jsonl
            .split(whereSeparator: \.isNewline)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return verify(lines: lines, topology: topology)
    }

    public static func verify(lines: [String], topology: BoardTopology = .standard) -> MatchVerificationReport {
        guard !lines.isEmpty else {
            return fail(.emptyLog)
        }

        let firstDecoded: MatchLogLine
        do {
            firstDecoded = try MatchLogCodec.decodeLine(lines[0])
        } catch {
            return fail(.malformedLine(lineNumber: 1, detail: error.localizedDescription))
        }

        guard case .header(let header) = firstDecoded else {
            return fail(.missingHeader)
        }

        guard header.schemaVersion == MatchLogSchema.currentVersion else {
            return fail(.unsupportedSchemaVersion(header.schemaVersion), header: header)
        }

        if let configSeed = header.configuration.seed, configSeed != header.seed {
            return fail(.seedMismatch(headerSeed: header.seed, configSeed: configSeed), header: header)
        }

        var config = header.configuration
        config.seed = header.seed
        var state = GameState.newMatch(configuration: config, topology: topology)
        var expectedStepIndex = 0
        var seenFooter: MatchLogFooter?

        for idx in 1..<lines.count {
            let lineNumber = idx + 1
            if seenFooter != nil {
                return fail(.unexpectedRecordAfterFooter(lineNumber: lineNumber), header: header, steps: expectedStepIndex)
            }

            let decoded: MatchLogLine
            do {
                decoded = try MatchLogCodec.decodeLine(lines[idx])
            } catch {
                return fail(.malformedLine(lineNumber: lineNumber, detail: error.localizedDescription), header: header, steps: expectedStepIndex)
            }

            switch decoded {
            case .header:
                return fail(.duplicateHeader(lineNumber: lineNumber), header: header, steps: expectedStepIndex)

            case .step(let record):
                guard record.stepIndex == expectedStepIndex else {
                    return fail(
                        .stepIndexMismatch(lineNumber: lineNumber, expected: expectedStepIndex, actual: record.stepIndex),
                        header: header,
                        steps: expectedStepIndex
                    )
                }

                if state.turnNumber != record.turn {
                    return fail(
                        .metadataMismatch(stepIndex: record.stepIndex, lineNumber: lineNumber, detail: "turn logged \(record.turn), replayed \(state.turnNumber)"),
                        header: header,
                        steps: expectedStepIndex
                    )
                }
                if state.currentPickIndex != record.pickIndex {
                    return fail(
                        .metadataMismatch(stepIndex: record.stepIndex, lineNumber: lineNumber, detail: "pickIndex logged \(record.pickIndex), replayed \(state.currentPickIndex)"),
                        header: header,
                        steps: expectedStepIndex
                    )
                }
                if state.phase != record.phaseBefore {
                    return fail(
                        .metadataMismatch(stepIndex: record.stepIndex, lineNumber: lineNumber, detail: "phaseBefore logged \(record.phaseBefore), replayed \(state.phase)"),
                        header: header,
                        steps: expectedStepIndex
                    )
                }
                if state.currentActor != record.actor {
                    return fail(
                        .metadataMismatch(stepIndex: record.stepIndex, lineNumber: lineNumber, detail: "actor logged \(record.actor), replayed \(String(describing: state.currentActor))"),
                        header: header,
                        steps: expectedStepIndex
                    )
                }

                let legal = LegalActionGenerator.legalActions(in: state)
                guard legal.contains(record.action) else {
                    return fail(
                        .illegalAction(
                            stepIndex: record.stepIndex,
                            lineNumber: lineNumber,
                            phase: state.phase,
                            action: record.action,
                            legalActions: legal
                        ),
                        header: header,
                        steps: expectedStepIndex
                    )
                }

                let purpleBefore = state.purple.scoreBreakdown.total
                let greenBefore = state.green.scoreBreakdown.total

                let nextState: GameState
                do {
                    nextState = try GameReducer.apply(record.action, to: state)
                } catch {
                    return fail(
                        .reducerFailure(stepIndex: record.stepIndex, lineNumber: lineNumber, detail: error.localizedDescription),
                        header: header,
                        steps: expectedStepIndex
                    )
                }

                let deltaPurple = nextState.purple.scoreBreakdown.total - purpleBefore
                let deltaGreen = nextState.green.scoreBreakdown.total - greenBefore
                if deltaPurple != record.scoreDeltaPurple || deltaGreen != record.scoreDeltaGreen {
                    return fail(
                        .scoreDeltaMismatch(
                            stepIndex: record.stepIndex,
                            lineNumber: lineNumber,
                            detail: "logged (P=\(record.scoreDeltaPurple), G=\(record.scoreDeltaGreen)), replayed (P=\(deltaPurple), G=\(deltaGreen))"
                        ),
                        header: header,
                        steps: expectedStepIndex
                    )
                }

                if nextState.phase != record.phaseAfter {
                    return fail(
                        .phaseAfterMismatch(
                            stepIndex: record.stepIndex,
                            lineNumber: lineNumber,
                            logged: record.phaseAfter,
                            replayed: nextState.phase
                        ),
                        header: header,
                        steps: expectedStepIndex
                    )
                }

                state = nextState
                expectedStepIndex += 1

            case .footer(let footer):
                seenFooter = footer
            }
        }

        guard let footer = seenFooter else {
            return fail(.missingFooter, header: header, steps: expectedStepIndex)
        }

        guard case .gameOver(let replayedSummary) = state.phase else {
            return fail(.matchDidNotReachGameOver(finalPhase: state.phase), header: header, steps: expectedStepIndex)
        }

        if footer.totalSteps != expectedStepIndex {
            return fail(
                .footerSummaryCountMismatch(detail: "totalSteps logged \(footer.totalSteps), replayed \(expectedStepIndex)"),
                header: header,
                steps: expectedStepIndex,
                summary: replayedSummary
            )
        }

        if footer.totalTurns != state.turnNumber {
            return fail(
                .footerSummaryCountMismatch(detail: "totalTurns logged \(footer.totalTurns), replayed \(state.turnNumber)"),
                header: header,
                steps: expectedStepIndex,
                summary: replayedSummary
            )
        }

        if footer.endgameTriggerReason != state.endgameTriggerReason {
            return fail(
                .footerSummaryCountMismatch(detail: "endgameTriggerReason logged \(String(describing: footer.endgameTriggerReason)), replayed \(String(describing: state.endgameTriggerReason))"),
                header: header,
                steps: expectedStepIndex,
                summary: replayedSummary
            )
        }

        if footer.finalScoreSummary != replayedSummary {
            return fail(
                .finalScoreMismatch(logged: footer.finalScoreSummary, replayed: replayedSummary),
                header: header,
                steps: expectedStepIndex,
                summary: replayedSummary
            )
        }

        return MatchVerificationReport(
            isValid: true,
            header: header,
            totalStepsReplayed: expectedStepIndex,
            replayedSummary: replayedSummary,
            failure: nil
        )
    }

    private static func fail(
        _ failure: MatchVerificationFailure,
        header: MatchLogHeader? = nil,
        steps: Int = 0,
        summary: FinalScoreSummary? = nil
    ) -> MatchVerificationReport {
        MatchVerificationReport(
            isValid: false,
            header: header,
            totalStepsReplayed: steps,
            replayedSummary: summary,
            failure: failure
        )
    }
}
