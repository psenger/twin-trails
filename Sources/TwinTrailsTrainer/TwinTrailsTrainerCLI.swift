import Foundation
import TwinTrailsEngine
import TwinTrailsAI

@main
struct TwinTrailsTrainerCLI {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        if args.contains("-h") || args.contains("--help") {
            printUsage()
            Foundation.exit(0)
        }

        var config = HRLTrainerConfig(
            outputURL: URL(fileURLWithPath: "Sources/TwinTrailsAI/Resources/Weights/hrl-weights.json")
        )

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
            case "--episodes", "-e":
                guard let v = nextValue(arg), let n = Int(v), n >= 4 else {
                    fputs("Error: --episodes must be an integer >= 4.\n", stderr)
                    Foundation.exit(1)
                }
                config.totalEpisodes = n
            case "--seed":
                guard let v = nextValue(arg), let s = UInt64(v) else {
                    fputs("Error: --seed must be a UInt64.\n", stderr)
                    Foundation.exit(1)
                }
                config.seed = s
            case "--output", "-o":
                guard let v = nextValue(arg) else { Foundation.exit(1) }
                config.outputURL = URL(fileURLWithPath: v)
            case "--verify-logs":
                guard let v = nextValue(arg) else { Foundation.exit(1) }
                config.verifyLogsDir = URL(fileURLWithPath: v)
            case "--verify-count":
                guard let v = nextValue(arg), let n = Int(v), n > 0 else {
                    fputs("Error: --verify-count must be a positive integer.\n", stderr)
                    Foundation.exit(1)
                }
                config.verifyCount = n
            case "--eval-games":
                guard let v = nextValue(arg), let n = Int(v), n >= 4 else {
                    fputs("Error: --eval-games must be an integer >= 4.\n", stderr)
                    Foundation.exit(1)
                }
                config.evalGames = n
            case "--eval-interval":
                guard let v = nextValue(arg), let n = Int(v), n > 0 else {
                    fputs("Error: --eval-interval must be a positive integer.\n", stderr)
                    Foundation.exit(1)
                }
                config.evalInterval = n
            case "--lr-worker":
                guard let v = nextValue(arg), let f = Float(v), f > 0 else {
                    fputs("Error: --lr-worker must be > 0.\n", stderr)
                    Foundation.exit(1)
                }
                config.lrWorker = f
            case "--lr-manager":
                guard let v = nextValue(arg), let f = Float(v), f > 0 else {
                    fputs("Error: --lr-manager must be > 0.\n", stderr)
                    Foundation.exit(1)
                }
                config.lrManager = f
            case "--stage1-ratio":
                guard let v = nextValue(arg), let d = Double(v), d > 0 && d <= 1.0 else {
                    fputs("Error: --stage1-ratio must be in (0, 1].\n", stderr)
                    Foundation.exit(1)
                }
                config.stage1Ratio = d
            default:
                fputs("Error: unknown option '\(arg)'.\n", stderr)
                printUsage()
                Foundation.exit(1)
            }
            i += 1
        }

        do {
            let trainer = HRLSelfPlayTrainer(config: config)
            let (_, metrics, verifiedLogs) = try trainer.run()
            let fileSize = (try? FileManager.default.attributesOfItem(atPath: config.outputURL.path)[.size] as? Int) ?? 0
            print("Training complete!")
            print(String(
                format: "  Final Sensei Eval: vsRandom=%.1f%% | vsHeuristic=%.1f%% | vsGrasshopper=%.1f%% | avgVP=%.2f",
                metrics.winRateVsRandom * 100.0,
                metrics.winRateVsHeuristic * 100.0,
                metrics.winRateVsGrasshopper * 100.0,
                metrics.averageVP
            ))
            print("  Saved weights to: \(config.outputURL.path) (\(fileSize) bytes)")
            if let verifyDir = config.verifyLogsDir {
                print("  Verified \(verifiedLogs) sampled JSONL match log(s) in \(verifyDir.path) (0 illegal actions).")
            }
            Foundation.exit(0)
        } catch {
            fputs("Error during training: \(error.localizedDescription)\n", stderr)
            Foundation.exit(1)
        }
    }

    private static func printUsage() {
        let usage = """
        TwinTrailsTrainer \(TwinTrailsAIModule.version)
        Pure-Swift two-stage HRL Manager-Worker self-play trainer.

        Options:
          --episodes, -e <count>     Total self-play episodes (default: 2000)
          --seed <uint64>            Base RNG seed (default: 2026)
          --output, -o <path>        Output weights JSON path
                                     (default: Sources/TwinTrailsAI/Resources/Weights/hrl-weights.json)
          --verify-logs <dir>        Write & verify sampled JSONL match logs in <dir>
          --verify-count <count>     Number of verification logs to write/check (default: 10)
          --eval-games <count>       Evaluation games per opponent (default: 60)
          --eval-interval <count>    Episodes between progress evaluations (default: 250)
          --lr-worker <float>        Worker Adam learning rate (default: 0.0025)
          --lr-manager <float>       Manager Adam learning rate (default: 0.0015)
          --stage1-ratio <double>    Fraction of episodes for Stage 1 Worker pre-training (default: 0.35)
        """
        print(usage)
    }
}
