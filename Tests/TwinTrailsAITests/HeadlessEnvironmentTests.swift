import Foundation
import Testing
import TwinTrailsEngine
@testable import TwinTrailsAI

@Suite("Headless Environment & Match Log Tests")
struct HeadlessEnvironmentTests {
    @Test func autoStepsInitialRollAndPilgrimDestinationWhileLoggingVerbatim() throws {
        let writer = MatchLogWriter()
        let config = MatchConfiguration(waveTileMode: .random, seed: 2026)
        var (env, initial) = try HeadlessEnvironment.start(
            configuration: config,
            purplePolicy: "testA",
            greenPolicy: "testB",
            logWriter: writer
        )

        // Initial .awaitingRoll must be auto-stepped before yielding to Purple's die selection.
        #expect(!initial.done)
        #expect(initial.actingPlayer == .purple)
        #expect(initial.events.count == 1)
        #expect(initial.events[0].action == .rollDice)
        #expect(initial.events[0].wasForced == true)
        #expect(initial.events[0].stepIndex == 0)
        if case .awaitingRoll(let active) = initial.events[0].phaseBefore {
            #expect(active == .purple)
        } else {
            Issue.record("Expected phaseBefore to be awaitingRoll")
        }
        #expect(initial.legalActions.contains(.selectDie(.pilgrim)))

        // Choosing Pilgrim die enters awaitingDestination with 1 legal move, which must auto-step too!
        let afterPilgrimDie = try env.step(action: .selectDie(.pilgrim))
        #expect(afterPilgrimDie.events.count == 2)
        #expect(afterPilgrimDie.events[0].action == .selectDie(.pilgrim))
        #expect(afterPilgrimDie.events[0].wasForced == false)
        #expect(afterPilgrimDie.events[0].stepIndex == 1)
        if case .movePilgrim = afterPilgrimDie.events[1].action {
            #expect(afterPilgrimDie.events[1].wasForced == true)
            #expect(afterPilgrimDie.events[1].stepIndex == 2)
        } else {
            Issue.record("Expected auto-stepped movePilgrim after selecting Pilgrim die, got \(afterPilgrimDie.events[1].action)")
        }

        // JSONL writer must contain header + 3 raw step lines (rollDice, selectDie, movePilgrim).
        #expect(writer.lines.count == 4)
        let decodedHeader = try MatchLogCodec.decodeLine(writer.lines[0])
        if case .header(let h) = decodedHeader {
            #expect(h.seed == 2026)
            #expect(h.purplePolicy == "testA")
            #expect(h.greenPolicy == "testB")
        } else {
            Issue.record("Expected header on line 0")
        }

        let decodedRoll = try MatchLogCodec.decodeLine(writer.lines[1])
        if case .step(let s) = decodedRoll {
            #expect(s.action == .rollDice)
            #expect(s.wasForced == true)
        } else {
            Issue.record("Expected step 0 on line 1")
        }
    }

    @Test func rejectsIllegalActionAndOutOfRangeIndexWithoutMutatingState() throws {
        var (env, _) = try HeadlessEnvironment.start(configuration: MatchConfiguration(seed: 11))
        let snapshotBefore = env.state
        let recordsBefore = env.records.count

        #expect(throws: HeadlessEnvironmentError.self) {
            try env.step(action: .rollDice)
        }
        #expect(env.state == snapshotBefore)
        #expect(env.records.count == recordsBefore)

        #expect(throws: HeadlessEnvironmentError.self) {
            try env.step(actionIndex: 99)
        }
        #expect(env.state == snapshotBefore)
        #expect(env.records.count == recordsBefore)
    }

    @Test func completesFullMatchAndWritesValidJSONLFileWithFooter() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("twintrails-env-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let logURL = tempDir.appendingPathComponent("match.jsonl")

        let writer = try MatchLogWriter(fileURL: logURL)
        var (env, _) = try HeadlessEnvironment.start(
            configuration: MatchConfiguration(waveTileMode: .random, seed: 303),
            purplePolicy: "fuzz",
            greenPolicy: "fuzz",
            logWriter: writer
        )
        var rng = SeededRNG(seed: 909)
        while !env.isDone {
            let legal = env.legalActions
            let nonSkip = legal.filter { $0 != .skipSpaceAction && $0 != .keepDrawnWares(indices: []) }
            let pool = nonSkip.isEmpty ? legal : nonSkip
            let chosen = pool.randomElement(using: &rng)!
            _ = try env.step(action: chosen)
        }
        try writer.close()

        #expect(env.footer != nil)
        let contents = try String(contentsOf: logURL, encoding: .utf8)
        let fileLines = contents.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        #expect(fileLines.count == env.records.count + 2)

        let lastLine = try MatchLogCodec.decodeLine(fileLines.last!)
        if case .footer(let f) = lastLine {
            #expect(f.totalSteps == env.records.count)
            #expect(f.finalScoreSummary == env.finalScoreSummary)
        } else {
            Issue.record("Expected footer as last line of JSONL file")
        }
    }
}
