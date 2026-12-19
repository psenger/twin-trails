import Foundation
import TwinTrailsEngine
import TwinTrailsAI

@main
struct TwinTrailsHeadlessCLI {
    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let subcommand = args.first else {
            printUsage()
            Foundation.exit(1)
        }

        let subArgs = Array(args.dropFirst())
        switch subcommand {
        case "simulate":
            let code = await runSimulate(args: subArgs)
            Foundation.exit(code)
        case "serve":
            let code = runServe()
            Foundation.exit(code)
        case "verify":
            let code = runVerify(args: subArgs)
            Foundation.exit(code)
        case "-h", "--help", "help":
            printUsage()
            Foundation.exit(0)
        default:
            fputs("Error: unknown subcommand '\(subcommand)'.\n", stderr)
            printUsage()
            Foundation.exit(1)
        }
    }

    // MARK: - simulate

    private struct SimulationSummary: Codable {
        let matches: Int
        let baseSeed: UInt64
        let waveTileMode: String
        let purplePolicy: String
        let greenPolicy: String
        let purpleWins: Int
        let greenWins: Int
        let ties: Int
        let avgPurpleVP: Double
        let avgGreenVP: Double
        let avgTurns: Double
        let avgRawSteps: Double
        let elapsedSeconds: Double
    }

    private enum CompassOption: String {
        case purple
        case green
        case alternate
    }

    private static func runSimulate(args: [String]) async -> Int32 {
        var matches = 10
        var baseSeed: UInt64 = 1
        var explicitSeeds: [UInt64]? = nil
        var waveModeRaw = "random"
        var waveSidesRaw = "A,A,A"
        var compassRaw = "purple"
        var purplePolicyRaw = "heuristic"
        var greenPolicyRaw = "random"
        var weightsPath: String? = nil
        var logDir: String? = nil
        var outputJSON = false

        var i = 0
        while i < args.count {
            let arg = args[i]
            func nextValue(_ flag: String) -> String? {
                guard i + 1 < args.count else {
                    fputs("Error: missing value for \(flag).\n", stderr)
                    return nil
                }
                i += 1
                return args[i]
            }

            switch arg {
            case "--matches", "-n":
                guard let v = nextValue(arg), let n = Int(v), n > 0 else {
                    fputs("Error: --matches must be a positive integer.\n", stderr)
                    return 1
                }
                matches = n
            case "--seed":
                guard let v = nextValue(arg), let s = UInt64(v) else {
                    fputs("Error: --seed must be an unsigned 64-bit integer.\n", stderr)
                    return 1
                }
                baseSeed = s
            case "--seeds":
                guard let v = nextValue(arg) else { return 1 }
                let parsed = v.split(separator: ",").compactMap { UInt64($0.trimmingCharacters(in: .whitespaces)) }
                guard !parsed.isEmpty else {
                    fputs("Error: --seeds requires comma-separated UInt64 values.\n", stderr)
                    return 1
                }
                explicitSeeds = parsed
                matches = parsed.count
            case "--wave-mode":
                guard let v = nextValue(arg) else { return 1 }
                waveModeRaw = v.lowercased()
            case "--wave-sides":
                guard let v = nextValue(arg) else { return 1 }
                waveSidesRaw = v
            case "--compass":
                guard let v = nextValue(arg) else { return 1 }
                compassRaw = v.lowercased()
            case "--purple":
                guard let v = nextValue(arg) else { return 1 }
                purplePolicyRaw = v.lowercased()
            case "--green":
                guard let v = nextValue(arg) else { return 1 }
                greenPolicyRaw = v.lowercased()
            case "--weights":
                guard let v = nextValue(arg) else { return 1 }
                weightsPath = v
            case "--log-dir":
                guard let v = nextValue(arg) else { return 1 }
                logDir = v
            case "--json":
                outputJSON = true
            case "-h", "--help":
                printUsage()
                return 0
            default:
                fputs("Error: unknown simulate option '\(arg)'.\n", stderr)
                return 1
            }
            i += 1
        }

        guard let waveMode = parseWaveMode(mode: waveModeRaw, sides: waveSidesRaw) else {
            fputs("Error: invalid --wave-mode '\(waveModeRaw)' or --wave-sides '\(waveSidesRaw)'.\n", stderr)
            return 1
        }
        guard let compassOption = CompassOption(rawValue: compassRaw) else {
            fputs("Error: --compass must be purple, green, or alternate.\n", stderr)
            return 1
        }
        guard let purplePolicy = parsePolicy(purplePolicyRaw) else {
            fputs("Error: --purple must be random, heuristic, grasshopper, deshi, tabibito, takumi, or sensei.\n", stderr)
            return 1
        }
        guard let greenPolicy = parsePolicy(greenPolicyRaw) else {
            fputs("Error: --green must be random, heuristic, grasshopper, deshi, tabibito, takumi, or sensei.\n", stderr)
            return 1
        }

        let explicitWeights: HRLWeights?
        if let weightsPath {
            do {
                explicitWeights = try HRLWeights.load(from: URL(fileURLWithPath: weightsPath))
            } catch {
                fputs("Error loading weights from \(weightsPath): \(error.localizedDescription)\n", stderr)
                return 1
            }
        } else {
            explicitWeights = nil
        }

        let startTime = Date()
        var purpleWins = 0
        var greenWins = 0
        var ties = 0
        var totalPurpleVP = 0
        var totalGreenVP = 0
        var totalTurns = 0
        var totalSteps = 0

        let seeds: [UInt64] = explicitSeeds ?? (0..<matches).map { baseSeed &+ UInt64($0) }

        do {
            if let logDir {
                try FileManager.default.createDirectory(at: URL(fileURLWithPath: logDir), withIntermediateDirectories: true)
            }

            for (idx, matchSeed) in seeds.enumerated() {
                let compass: PlayerColor
                switch compassOption {
                case .purple: compass = .purple
                case .green: compass = .green
                case .alternate: compass = (idx % 2 == 0) ? .purple : .green
                }

                let config = MatchConfiguration(
                    purpleName: "Purple (\(purplePolicy.label))",
                    greenName: "Green (\(greenPolicy.label))",
                    purpleController: .ai,
                    greenController: .ai,
                    compassPlayer: compass,
                    waveTileMode: waveMode,
                    seed: matchSeed
                )

                var writer: MatchLogWriter? = nil
                if let logDir {
                    let fileName = String(format: "match-%04d-seed-%llu.jsonl", idx, matchSeed)
                    writer = try MatchLogWriter(fileURL: URL(fileURLWithPath: logDir).appendingPathComponent(fileName))
                }

                let purpleBot = try makeController(policy: purplePolicy, weights: explicitWeights, seed: matchSeed &* 6364136223846793005 &+ 17)
                let greenBot = try makeController(policy: greenPolicy, weights: explicitWeights, seed: matchSeed &* 6364136223846793005 &+ 31)

                var (env, _) = try HeadlessEnvironment.start(
                    configuration: config,
                    purplePolicy: purplePolicy.label,
                    greenPolicy: greenPolicy.label,
                    logWriter: writer
                )

                var guardCounter = 0
                while !env.isDone {
                    guard let actor = env.state.currentActor else { break }
                    let legal = env.legalActions
                    let bot = actor == .purple ? purpleBot : greenBot
                    let chosen = await bot.chooseAction(in: env.state, legalActions: legal)
                    _ = try env.step(action: chosen)
                    guardCounter += 1
                    if guardCounter > 10_000 {
                        fputs("Error: match \(idx) (seed \(matchSeed)) exceeded 10,000 decision steps.\n", stderr)
                        return 2
                    }
                }
                try writer?.close()

                guard let summary = env.finalScoreSummary else {
                    fputs("Error: match \(idx) ended without FinalScoreSummary.\n", stderr)
                    return 2
                }

                switch summary.winner {
                case .purple: purpleWins += 1
                case .green: greenWins += 1
                case nil: ties += 1
                }
                totalPurpleVP += summary.purple.total
                totalGreenVP += summary.green.total
                totalTurns += env.state.turnNumber
                totalSteps += env.records.count
            }
        } catch {
            fputs("Error during simulation: \(error.localizedDescription)\n", stderr)
            return 1
        }

        let elapsed = Date().timeIntervalSince(startTime)
        let countD = Double(seeds.count)
        let summary = SimulationSummary(
            matches: seeds.count,
            baseSeed: seeds.first ?? baseSeed,
            waveTileMode: waveModeRaw == "manual" ? "manual(\(waveSidesRaw))" : waveModeRaw,
            purplePolicy: purplePolicy.label,
            greenPolicy: greenPolicy.label,
            purpleWins: purpleWins,
            greenWins: greenWins,
            ties: ties,
            avgPurpleVP: Double(totalPurpleVP) / countD,
            avgGreenVP: Double(totalGreenVP) / countD,
            avgTurns: Double(totalTurns) / countD,
            avgRawSteps: Double(totalSteps) / countD,
            elapsedSeconds: elapsed
        )

        if outputJSON {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? encoder.encode(summary), let str = String(data: data, encoding: .utf8) {
                print(str)
            }
        } else {
            let pPct = (Double(purpleWins) / countD) * 100.0
            let gPct = (Double(greenWins) / countD) * 100.0
            let tPct = (Double(ties) / countD) * 100.0
            print("Simulated \(summary.matches) matches [wave=\(summary.waveTileMode), purple=\(summary.purplePolicy), green=\(summary.greenPolicy)] in \(String(format: "%.2f", elapsed))s")
            print(String(format: "  Wins: Purple %d (%.1f%%) | Green %d (%.1f%%) | Ties %d (%.1f%%)", purpleWins, pPct, greenWins, gPct, ties, tPct))
            print(String(format: "  Avg VP: Purple %.2f | Green %.2f", summary.avgPurpleVP, summary.avgGreenVP))
            print(String(format: "  Avg Turns: %.2f | Avg Raw Steps: %.2f", summary.avgTurns, summary.avgRawSteps))
            if let logDir {
                print("  Match logs written to: \(logDir)")
            }
        }
        return 0
    }

    // MARK: - serve

    private static func runServe() -> Int32 {
        var session = NDJSONProtocolSession()
        while let line = readLine(strippingNewline: true) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            let (response, shouldQuit) = session.handleLine(trimmed)
            do {
                let encoded = try NDJSONProtocolSession.encodeResponse(response)
                print(encoded)
                fflush(stdout)
            } catch {
                fputs("Error encoding NDJSON response: \(error.localizedDescription)\n", stderr)
                return 1
            }
            if shouldQuit {
                break
            }
        }
        return 0
    }

    // MARK: - verify

    private static func runVerify(args: [String]) -> Int32 {
        if args.isEmpty || args.contains("-h") || args.contains("--help") {
            fputs("Usage: TwinTrailsHeadless verify <file.jsonl | directory> [...]\n", stderr)
            return args.isEmpty ? 1 : 0
        }

        let fm = FileManager.default
        var filesToCheck: [URL] = []

        for path in args {
            let url = URL(fileURLWithPath: path)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else {
                fputs("Error: path does not exist: \(path)\n", stderr)
                return 1
            }
            if isDir.boolValue {
                if let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey]) {
                    for case let fileURL as URL in enumerator where fileURL.pathExtension.lowercased() == "jsonl" {
                        filesToCheck.append(fileURL)
                    }
                }
            } else {
                filesToCheck.append(url)
            }
        }

        filesToCheck.sort { $0.path < $1.path }
        guard !filesToCheck.isEmpty else {
            fputs("Error: no .jsonl match logs found to verify.\n", stderr)
            return 1
        }

        var passed = 0
        var failed = 0
        var totalSteps = 0

        for fileURL in filesToCheck {
            do {
                let report = try MatchLogVerifier.verify(fileURL: fileURL)
                if report.isValid {
                    passed += 1
                    totalSteps += report.totalStepsReplayed
                } else {
                    failed += 1
                    let detail = report.failure?.localizedDescription ?? "Unknown verification failure"
                    fputs("FAIL \(fileURL.path): \(detail)\n", stderr)
                }
            } catch {
                failed += 1
                fputs("FAIL \(fileURL.path): \(error.localizedDescription)\n", stderr)
            }
        }

        print("Verified \(filesToCheck.count) match log(s): \(passed) passed, \(failed) failed (\(totalSteps) raw steps replayed, 0 illegal actions in passed logs).")
        return failed == 0 ? 0 : 1
    }

    // MARK: - Helpers

    private enum SimPolicy {
        case baseline(BaselineBot.Strategy)
        case hrl(AIDifficulty)

        var label: String {
            switch self {
            case .baseline(let s): return s.rawValue
            case .hrl(let d): return d.rawValue
            }
        }
    }

    private static func parsePolicy(_ raw: String) -> SimPolicy? {
        if let s = BaselineBot.Strategy(rawValue: raw) {
            return .baseline(s)
        }
        if let d = AIDifficulty(rawValue: raw) {
            return .hrl(d)
        }
        return nil
    }

    private static func makeController(policy: SimPolicy, weights: HRLWeights?, seed: UInt64) throws -> any PlayerController {
        switch policy {
        case .baseline(let s):
            return BaselineBot(strategy: s, seed: seed)
        case .hrl(let diff):
            if let weights {
                return try HRLPlayerController(difficulty: diff, weights: weights, seed: seed)
            }
            return HRLPlayerController.bundled(difficulty: diff, seed: seed)
        }
    }

    private static func parseWaveMode(mode: String, sides: String) -> WaveTileMode? {
        switch mode {
        case "random":
            return .random
        case "disabled":
            return .disabled
        case "manual":
            let tokens = sides.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            guard tokens.count == 3 else { return nil }
            func parseSide(_ s: String) -> WaveTileSide? {
                switch s {
                case "a", "sidea": return .sideA
                case "b", "sideb": return .sideB
                default: return nil
                }
            }
            guard let p = parseSide(tokens[0]),
                  let m = parseSide(tokens[1]),
                  let a = parseSide(tokens[2]) else {
                return nil
            }
            return .manual(pilgrim: p, merchant: m, artist: a)
        default:
            return nil
        }
    }

    private static func printUsage() {
        let usage = """
        TwinTrailsHeadless \(TwinTrailsAIModule.version)

        Subcommands:
          simulate [options]
            --matches, -n <count>            Number of matches to run (default: 10)
            --seed <uint64>                  Base seed for sequential matches (default: 1)
            --seeds <s1,s2,...>              Explicit comma-separated seeds
            --wave-mode <random|manual|disabled>  Wave tile mode (default: random)
            --wave-sides <A|B>,<A|B>,<A|B>   Pilgrim,Merchant,Artist sides for manual mode (default: A,A,A)
            --compass <purple|green|alternate>    Starting compass player (default: purple)
            --purple <random|heuristic|grasshopper|deshi|tabibito|takumi|sensei>  Purple player policy (default: heuristic)
            --green <random|heuristic|grasshopper|deshi|tabibito|takumi|sensei>   Green player policy (default: random)
            --weights <path>                 Explicit HRL weights JSON path (default: bundled)
            --log-dir <path>                 Write one JSONL match log per match into directory
            --json                           Print summary statistics as JSON

          serve
            Runs the line-delimited JSON (NDJSON) environment server over stdin/stdout.
            Commands: reset, step, quit.

          verify <file.jsonl | directory> [...]
            Replays every JSONL match log from its logged seed through LegalActionGenerator
            and GameReducer, confirming zero illegal actions and matching FinalScoreSummary.
        """
        print(usage)
    }
}
