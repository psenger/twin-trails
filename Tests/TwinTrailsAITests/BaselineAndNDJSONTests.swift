import Foundation
import Testing
import TwinTrailsEngine
@testable import TwinTrailsAI

@Suite("Baseline Bot & NDJSON Protocol Tests")
struct BaselineAndNDJSONTests {
    @Test func heuristicBotBeatsRandomBotOverBatchAndPassesVerifier() throws {
        var heuristicWins = 0
        let matchCount = 24
        let modes: [WaveTileMode] = [
            .random,
            .disabled,
            .manual(pilgrim: .sideA, merchant: .sideB, artist: .sideA),
            .manual(pilgrim: .sideB, merchant: .sideA, artist: .sideB)
        ]

        for i in 0..<matchCount {
            let seed = UInt64(1000 + i)
            let mode = modes[i % modes.count]
            let writer = MatchLogWriter()
            let config = MatchConfiguration(
                compassPlayer: i % 2 == 0 ? .purple : .green,
                waveTileMode: mode,
                seed: seed
            )
            let purpleBot = BaselineBot(strategy: .heuristic, seed: seed &+ 11)
            let greenBot = BaselineBot(strategy: .random, seed: seed &+ 29)

            var (env, _) = try HeadlessEnvironment.start(
                configuration: config,
                purplePolicy: "heuristic",
                greenPolicy: "random",
                logWriter: writer
            )

            while !env.isDone {
                let actor = try #require(env.state.currentActor)
                let bot = actor == .purple ? purpleBot : greenBot
                let action = bot.chooseActionSync(in: env.state, legalActions: env.legalActions)
                _ = try env.step(action: action)
            }

            let report = MatchLogVerifier.verify(lines: writer.lines)
            #expect(report.isValid, "Match \(i) failed verification: \(String(describing: report.failure))")
            if report.replayedSummary?.winner == .purple {
                heuristicWins += 1
            }
        }

        // Heuristic bot should clearly outperform random bot across 24 matches.
        #expect(heuristicWins >= 16, "Expected heuristic bot to win at least 16/24 matches, won \(heuristicWins)")
    }

    @Test func ndjsonProtocolStepsFullMatchAndRejectsIllegalActions() throws {
        var session = NDJSONProtocolSession()

        // Sending step before reset must fail cleanly without crashing.
        let (beforeReset, quitBefore) = session.handle(NDJSONRequest(command: "step", actionIndex: 0))
        #expect(!beforeReset.ok)
        #expect(beforeReset.errorCode == "no_active_match")
        #expect(!quitBefore)

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("twintrails-ndjson-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let logURL = tempDir.appendingPathComponent("ndjson-match.jsonl")

        // Reset with manual Wave tiles and explicit log path.
        let resetReq = NDJSONRequest(
            command: "reset",
            seed: 4242,
            waveTileMode: .manual(pilgrim: .sideB, merchant: .sideA, artist: .sideB),
            compassPlayer: .green,
            purplePolicy: "ndjson_client",
            greenPolicy: "ndjson_client",
            logPath: logURL.path
        )
        let (resetResp, quitReset) = session.handle(resetReq)
        #expect(resetResp.ok)
        #expect(!quitReset)
        #expect(resetResp.done == false)
        #expect(resetResp.actingPlayer == .green)
        #expect(resetResp.observation?.waveTiles.count == 3)
        #expect((resetResp.legalActions?.count ?? 0) == 3)
        #expect(resetResp.events?.first?.action == .rollDice)

        // Reject out-of-range action index without mutating state!
        let stateBeforeIllegal = session.environment?.state
        let (badIdxResp, _) = session.handle(NDJSONRequest(command: "step", actionIndex: 999))
        #expect(!badIdxResp.ok)
        #expect(badIdxResp.errorCode == "action_index_out_of_range")
        #expect(session.environment?.state == stateBeforeIllegal)

        // Reject illegal explicit action without mutating state!
        let (badActionResp, _) = session.handle(NDJSONRequest(command: "step", action: .rollDice))
        #expect(!badActionResp.ok)
        #expect(badActionResp.errorCode == "illegal_action")
        #expect(session.environment?.state == stateBeforeIllegal)

        // Reject malformed JSON line gracefully.
        let (malformedResp, _) = session.handleLine("{not valid json")
        #expect(!malformedResp.ok)
        #expect(malformedResp.errorCode == "invalid_json")

        // Step the entire match via NDJSON lines using actionIndex until done == true.
        var lastResp = resetResp
        let bot = BaselineBot(strategy: .heuristic, seed: 88)
        while lastResp.done != true {
            let obs = try #require(lastResp.observation)
            let legal = try #require(lastResp.legalActions)
            let chosen = bot.chooseActionSync(observation: obs, legalActions: legal)
            let chosenIdx = try #require(legal.firstIndex(of: chosen))

            let stepLine = #"{"command":"step","actionIndex":\#(chosenIdx)}"#
            let (stepResp, shouldQuit) = session.handleLine(stepLine)
            #expect(stepResp.ok)
            #expect(!shouldQuit)
            // Verify response encodes cleanly as single-line NDJSON.
            let encoded = try NDJSONProtocolSession.encodeResponse(stepResp)
            #expect(!encoded.contains("\n"))
            lastResp = stepResp
        }

        #expect(lastResp.done == true)
        #expect(lastResp.finalScoreSummary != nil)

        // Quit cleanly.
        let (quitResp, shouldQuit) = session.handleLine(#"{"command":"quit"}"#)
        #expect(quitResp.ok)
        #expect(quitResp.quit == true)
        #expect(shouldQuit)

        // Verify the JSONL log written during the NDJSON match!
        let report = try MatchLogVerifier.verify(fileURL: logURL)
        #expect(report.isValid, "NDJSON match log failed verification: \(String(describing: report.failure))")
        #expect(report.replayedSummary == lastResp.finalScoreSummary)
    }
}
