import Foundation
import Testing
import TwinTrailsEngine
@testable import TwinTrailsAI

@Suite("Match Log Verifier Tests")
struct MatchLogVerifierTests {
    private func generateValidLog(seed: UInt64, waveMode: WaveTileMode = .random) throws -> [String] {
        let writer = MatchLogWriter()
        var (env, _) = try HeadlessEnvironment.start(
            configuration: MatchConfiguration(waveTileMode: waveMode, seed: seed),
            purplePolicy: "fuzzA",
            greenPolicy: "fuzzB",
            logWriter: writer
        )
        var rng = SeededRNG(seed: seed &+ 12345)
        while !env.isDone {
            let legal = env.legalActions
            let nonSkip = legal.filter { $0 != .skipSpaceAction && $0 != .keepDrawnWares(indices: []) }
            let pool = nonSkip.isEmpty ? legal : nonSkip
            _ = try env.step(action: pool.randomElement(using: &rng)!)
        }
        return writer.lines
    }

    @Test func validLogsPassAcrossAllWaveTileModes() throws {
        let modes: [WaveTileMode] = [
            .disabled,
            .random,
            .manual(pilgrim: .sideA, merchant: .sideB, artist: .sideA),
            .manual(pilgrim: .sideB, merchant: .sideA, artist: .sideB)
        ]

        for (idx, mode) in modes.enumerated() {
            let lines = try generateValidLog(seed: UInt64(500 + idx), waveMode: mode)
            let report = MatchLogVerifier.verify(lines: lines)
            #expect(report.isValid, "Expected valid log for mode \(mode), failure: \(String(describing: report.failure))")
            #expect(report.failure == nil)
            #expect(report.totalStepsReplayed == lines.count - 2)
            #expect(report.replayedSummary != nil)
        }
    }

    @Test func detectsTamperedIllegalActionInLog() throws {
        var lines = try generateValidLog(seed: 601, waveMode: .random)
        // Line 2 (index 2) is step 1 (awaitingDieSelection). Replace its action with an illegal .rollDice.
        let decoded = try MatchLogCodec.decodeLine(lines[2])
        guard case .step(let original) = decoded else {
            Issue.record("Expected step record at index 2")
            return
        }
        let tampered = MatchLogRecord(
            stepIndex: original.stepIndex,
            turn: original.turn,
            pickIndex: original.pickIndex,
            phaseBefore: original.phaseBefore,
            actor: original.actor,
            wasForced: original.wasForced,
            action: .rollDice,
            scoreDeltaPurple: original.scoreDeltaPurple,
            scoreDeltaGreen: original.scoreDeltaGreen,
            phaseAfter: original.phaseAfter,
            explanation: original.explanation
        )
        lines[2] = try MatchLogCodec.encodeLine(.step(tampered))

        let report = MatchLogVerifier.verify(lines: lines)
        #expect(!report.isValid)
        if case .illegalAction(let stepIndex, _, _, let action, _) = report.failure {
            #expect(stepIndex == 1)
            #expect(action == .rollDice)
        } else {
            Issue.record("Expected illegalAction failure, got \(String(describing: report.failure))")
        }
    }

    @Test func detectsTamperedWinnerInFooter() throws {
        var lines = try generateValidLog(seed: 602, waveMode: .disabled)
        let lastIdx = lines.count - 1
        let decoded = try MatchLogCodec.decodeLine(lines[lastIdx])
        guard case .footer(let original) = decoded else {
            Issue.record("Expected footer record at last line")
            return
        }

        let fakeWinner: PlayerColor = (original.finalScoreSummary.winner == .purple) ? .green : .purple
        let tamperedSummary = FinalScoreSummary(
            purple: original.finalScoreSummary.purple,
            green: original.finalScoreSummary.green,
            winner: fakeWinner,
            decidedByTiebreaker: original.finalScoreSummary.decidedByTiebreaker
        )
        let tamperedFooter = MatchLogFooter(
            totalSteps: original.totalSteps,
            totalTurns: original.totalTurns,
            endgameTriggerReason: original.endgameTriggerReason,
            finalScoreSummary: tamperedSummary
        )
        lines[lastIdx] = try MatchLogCodec.encodeLine(.footer(tamperedFooter))

        let report = MatchLogVerifier.verify(lines: lines)
        #expect(!report.isValid)
        if case .finalScoreMismatch(let logged, let replayed) = report.failure {
            #expect(logged.winner == fakeWinner)
            #expect(replayed == original.finalScoreSummary)
        } else {
            Issue.record("Expected finalScoreMismatch failure, got \(String(describing: report.failure))")
        }
    }

    @Test func detectsTruncatedLogMissingFooter() throws {
        var lines = try generateValidLog(seed: 603, waveMode: .random)
        lines.removeLast()

        let report = MatchLogVerifier.verify(lines: lines)
        #expect(!report.isValid)
        #expect(report.failure == .missingFooter)
    }
}
