import Foundation
import TwinTrailsEngine

public enum HRLWeightsError: Error, LocalizedError, Equatable, Sendable {
    case unsupportedSchemaVersion(Int)
    case dimensionMismatch(String)
    case bundledWeightsNotFound

    public var errorDescription: String? {
        switch self {
        case .unsupportedSchemaVersion(let v):
            return "Unsupported HRL weights schema version \(v)."
        case .dimensionMismatch(let detail):
            return "HRL weights dimension mismatch: \(detail)"
        case .bundledWeightsNotFound:
            return "Bundled hrl-weights.json resource could not be located."
        }
    }
}

public struct HRLArchitectureSpec: Codable, Equatable, Sendable {
    public let obsDim: Int
    public let goalCount: Int
    public let actionDim: Int
    public let managerHiddenDim: Int
    public let workerHiddenDim: Int
    public let workerValueHiddenDim: Int

    public var workerInputDim: Int {
        obsDim + goalCount + actionDim
    }

    public var workerValueInputDim: Int {
        obsDim + goalCount
    }

    public static let `default` = HRLArchitectureSpec(
        obsDim: ObservationEncoder.featureDimension,
        goalCount: ManagerGoal.allCases.count,
        actionDim: ActionFeatureEncoder.featureDimension,
        managerHiddenDim: 64,
        workerHiddenDim: 64,
        workerValueHiddenDim: 32
    )

    public init(
        obsDim: Int,
        goalCount: Int,
        actionDim: Int,
        managerHiddenDim: Int,
        workerHiddenDim: Int,
        workerValueHiddenDim: Int
    ) {
        self.obsDim = obsDim
        self.goalCount = goalCount
        self.actionDim = actionDim
        self.managerHiddenDim = managerHiddenDim
        self.workerHiddenDim = workerHiddenDim
        self.workerValueHiddenDim = workerValueHiddenDim
    }
}

public struct HRLTrainingMetadata: Codable, Equatable, Sendable {
    public var episodes: Int
    public var seed: UInt64
    public var trainedAtISO8601: String
    public var winRateVsRandom: Double
    public var winRateVsHeuristic: Double
    public var averageVP: Double
    public var notes: String

    public init(
        episodes: Int = 0,
        seed: UInt64 = 0,
        trainedAtISO8601: String = "",
        winRateVsRandom: Double = 0.0,
        winRateVsHeuristic: Double = 0.0,
        averageVP: Double = 0.0,
        notes: String = ""
    ) {
        self.episodes = episodes
        self.seed = seed
        self.trainedAtISO8601 = trainedAtISO8601
        self.winRateVsRandom = winRateVsRandom
        self.winRateVsHeuristic = winRateVsHeuristic
        self.averageVP = averageVP
        self.notes = notes
    }
}

public struct ManagerWeights: Codable, Equatable, Sendable {
    /// Row-major [managerHiddenDim x obsDim]
    public var w1: [Float]
    /// [managerHiddenDim]
    public var b1: [Float]
    /// Row-major [goalCount x managerHiddenDim]
    public var wPolicy: [Float]
    /// [goalCount]
    public var bPolicy: [Float]
    /// [managerHiddenDim]
    public var wValue: [Float]
    /// Scalar bias stored as 1-element array or Float
    public var bValue: Float

    public init(
        w1: [Float],
        b1: [Float],
        wPolicy: [Float],
        bPolicy: [Float],
        wValue: [Float],
        bValue: Float
    ) {
        self.w1 = w1
        self.b1 = b1
        self.wPolicy = wPolicy
        self.bPolicy = bPolicy
        self.wValue = wValue
        self.bValue = bValue
    }
}

public struct WorkerWeights: Codable, Equatable, Sendable {
    /// Row-major [workerHiddenDim x workerInputDim]
    public var w1: [Float]
    /// [workerHiddenDim]
    public var b1: [Float]
    /// [workerHiddenDim]
    public var wLogit: [Float]
    /// Scalar bias
    public var bLogit: Float

    /// Row-major [workerValueHiddenDim x workerValueInputDim]
    public var wVal1: [Float]
    /// [workerValueHiddenDim]
    public var bVal1: [Float]
    /// [workerValueHiddenDim]
    public var wValOut: [Float]
    /// Scalar bias
    public var bValOut: Float

    public init(
        w1: [Float],
        b1: [Float],
        wLogit: [Float],
        bLogit: Float,
        wVal1: [Float],
        bVal1: [Float],
        wValOut: [Float],
        bValOut: Float
    ) {
        self.w1 = w1
        self.b1 = b1
        self.wLogit = wLogit
        self.bLogit = bLogit
        self.wVal1 = wVal1
        self.bVal1 = bVal1
        self.wValOut = wValOut
        self.bValOut = bValOut
    }
}

/// Versioned, compact JSON-serializable HRL Manager + Worker network weights.
public struct HRLWeights: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let architecture: HRLArchitectureSpec
    public var metadata: HRLTrainingMetadata
    public var manager: ManagerWeights
    public var worker: WorkerWeights

    public init(
        schemaVersion: Int = HRLWeights.currentSchemaVersion,
        architecture: HRLArchitectureSpec = .default,
        metadata: HRLTrainingMetadata = HRLTrainingMetadata(),
        manager: ManagerWeights,
        worker: WorkerWeights
    ) {
        self.schemaVersion = schemaVersion
        self.architecture = architecture
        self.metadata = metadata
        self.manager = manager
        self.worker = worker
    }

    public func validate() throws {
        guard schemaVersion == Self.currentSchemaVersion else {
            throw HRLWeightsError.unsupportedSchemaVersion(schemaVersion)
        }
        let a = architecture
        guard a.obsDim == ObservationEncoder.featureDimension else {
            throw HRLWeightsError.dimensionMismatch("obsDim \(a.obsDim) != \(ObservationEncoder.featureDimension)")
        }
        guard a.goalCount == ManagerGoal.allCases.count else {
            throw HRLWeightsError.dimensionMismatch("goalCount \(a.goalCount) != \(ManagerGoal.allCases.count)")
        }
        guard a.actionDim == ActionFeatureEncoder.featureDimension else {
            throw HRLWeightsError.dimensionMismatch("actionDim \(a.actionDim) != \(ActionFeatureEncoder.featureDimension)")
        }
        guard manager.w1.count == a.managerHiddenDim * a.obsDim,
              manager.b1.count == a.managerHiddenDim,
              manager.wPolicy.count == a.goalCount * a.managerHiddenDim,
              manager.bPolicy.count == a.goalCount,
              manager.wValue.count == a.managerHiddenDim else {
            throw HRLWeightsError.dimensionMismatch("Manager weight shapes do not match architecture spec.")
        }
        guard worker.w1.count == a.workerHiddenDim * a.workerInputDim,
              worker.b1.count == a.workerHiddenDim,
              worker.wLogit.count == a.workerHiddenDim,
              worker.wVal1.count == a.workerValueHiddenDim * a.workerValueInputDim,
              worker.bVal1.count == a.workerValueHiddenDim,
              worker.wValOut.count == a.workerValueHiddenDim else {
            throw HRLWeightsError.dimensionMismatch("Worker weight shapes do not match architecture spec.")
        }
    }

    /// Deterministic Xavier-uniform initialization for training or test fixtures.
    public static func xavierInitialized(
        seed: UInt64 = 42,
        architecture: HRLArchitectureSpec = .default
    ) -> HRLWeights {
        var rng = SeededRNG(seed: seed)

        func uniform(count: Int, fanIn: Int, fanOut: Int) -> [Float] {
            let limit = sqrt(6.0 / Float(fanIn + fanOut))
            var out = [Float](repeating: 0.0, count: count)
            for i in 0..<count {
                let u = Float(rng.next() & 0x00FF_FFFF) / Float(0x0100_0000) // [0, 1)
                out[i] = (u * 2.0 - 1.0) * limit
            }
            return out
        }

        let a = architecture
        let manager = ManagerWeights(
            w1: uniform(count: a.managerHiddenDim * a.obsDim, fanIn: a.obsDim, fanOut: a.managerHiddenDim),
            b1: [Float](repeating: 0.0, count: a.managerHiddenDim),
            wPolicy: uniform(count: a.goalCount * a.managerHiddenDim, fanIn: a.managerHiddenDim, fanOut: a.goalCount),
            bPolicy: [Float](repeating: 0.0, count: a.goalCount),
            wValue: uniform(count: a.managerHiddenDim, fanIn: a.managerHiddenDim, fanOut: 1),
            bValue: 0.0
        )

        let worker = WorkerWeights(
            w1: uniform(count: a.workerHiddenDim * a.workerInputDim, fanIn: a.workerInputDim, fanOut: a.workerHiddenDim),
            b1: [Float](repeating: 0.0, count: a.workerHiddenDim),
            wLogit: uniform(count: a.workerHiddenDim, fanIn: a.workerHiddenDim, fanOut: 1),
            bLogit: 0.0,
            wVal1: uniform(count: a.workerValueHiddenDim * a.workerValueInputDim, fanIn: a.workerValueInputDim, fanOut: a.workerValueHiddenDim),
            bVal1: [Float](repeating: 0.0, count: a.workerValueHiddenDim),
            wValOut: uniform(count: a.workerValueHiddenDim, fanIn: a.workerValueHiddenDim, fanOut: 1),
            bValOut: 0.0
        )

        return HRLWeights(
            schemaVersion: currentSchemaVersion,
            architecture: a,
            metadata: HRLTrainingMetadata(episodes: 0, seed: seed, notes: "xavier-init"),
            manager: manager,
            worker: worker
        )
    }

    /// Rounds all floating-point parameters to 5 decimal places for compact JSON serialization.
    public func quantizedForStorage() -> HRLWeights {
        func q(_ v: [Float]) -> [Float] {
            v.map { (Foundation.round($0 * 100_000.0)) / 100_000.0 }
        }
        func q1(_ x: Float) -> Float {
            (Foundation.round(x * 100_000.0)) / 100_000.0
        }
        return HRLWeights(
            schemaVersion: schemaVersion,
            architecture: architecture,
            metadata: metadata,
            manager: ManagerWeights(
                w1: q(manager.w1),
                b1: q(manager.b1),
                wPolicy: q(manager.wPolicy),
                bPolicy: q(manager.bPolicy),
                wValue: q(manager.wValue),
                bValue: q1(manager.bValue)
            ),
            worker: WorkerWeights(
                w1: q(worker.w1),
                b1: q(worker.b1),
                wLogit: q(worker.wLogit),
                bLogit: q1(worker.bLogit),
                wVal1: q(worker.wVal1),
                bVal1: q(worker.bVal1),
                wValOut: q(worker.wValOut),
                bValOut: q1(worker.bValOut)
            )
        )
    }

    public func encodeJSONData(quantize: Bool = false) throws -> Data {
        let payload = quantize ? quantizedForStorage() : self
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(payload)
    }

    public static func decodeJSONData(_ data: Data) throws -> HRLWeights {
        let weights = try JSONDecoder().decode(HRLWeights.self, from: data)
        try weights.validate()
        return weights
    }

    public func save(to url: URL, quantize: Bool = true) throws {
        let data = try encodeJSONData(quantize: quantize)
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    public static func load(from url: URL) throws -> HRLWeights {
        let data = try Data(contentsOf: url)
        return try decodeJSONData(data)
    }

    /// Loads `hrl-weights.json` from `TwinTrailsAI`'s SwiftPM resource bundle.
    public static func loadBundled() throws -> HRLWeights {
        if let url = Bundle.module.url(forResource: "hrl-weights", withExtension: "json", subdirectory: "Weights") {
            return try load(from: url)
        }
        if let url = Bundle.module.url(forResource: "hrl-weights", withExtension: "json") {
            return try load(from: url)
        }
        throw HRLWeightsError.bundledWeightsNotFound
    }
}

public struct ManagerForwardOutput: Equatable, Sendable {
    public let hidden: [Float]
    public let logits: [Float]
    public let probabilities: [Float]
    public let value: Float

    public init(hidden: [Float], logits: [Float], probabilities: [Float], value: Float) {
        self.hidden = hidden
        self.logits = logits
        self.probabilities = probabilities
        self.value = value
    }
}

public struct WorkerForwardOutput: Equatable, Sendable {
    public let inputs: [[Float]]
    public let hiddens: [[Float]]
    public let logits: [Float]
    public let probabilities: [Float]
    public let valueInput: [Float]
    public let valueHidden: [Float]
    public let value: Float

    public init(
        inputs: [[Float]],
        hiddens: [[Float]],
        logits: [Float],
        probabilities: [Float],
        valueInput: [Float],
        valueHidden: [Float],
        value: Float
    ) {
        self.inputs = inputs
        self.hiddens = hiddens
        self.logits = logits
        self.probabilities = probabilities
        self.valueInput = valueInput
        self.valueHidden = valueHidden
        self.value = value
    }
}

/// Pure-Swift, deterministic Manager–Worker MLP inference (and training helper) for Twin Trails HRL.
public struct HRLNetwork: Equatable, Sendable {
    public var weights: HRLWeights

    public init(weights: HRLWeights) throws {
        try weights.validate()
        self.weights = weights
    }

    public init(validatedWeights weights: HRLWeights) {
        self.weights = weights
    }

    // MARK: - Inference

    /// Evaluates the Manager MLP on a 139-float observation vector.
    public func forwardManager(observationFeatures obs: [Float]) -> ManagerForwardOutput {
        let a = weights.architecture
        let m = weights.manager
        let hiddenDim = a.managerHiddenDim
        let obsDim = a.obsDim
        let goalCount = a.goalCount

        var hidden = [Float](repeating: 0.0, count: hiddenDim)
        m.w1.withUnsafeBufferPointer { w1Ptr in
            obs.withUnsafeBufferPointer { obsPtr in
                for j in 0..<hiddenDim {
                    let rowOffset = j * obsDim
                    var sum = m.b1[j]
                    for i in 0..<obsDim {
                        sum += w1Ptr[rowOffset + i] * obsPtr[i]
                    }
                    hidden[j] = sum > 0.0 ? sum : 0.0
                }
            }
        }

        var logits = [Float](repeating: 0.0, count: goalCount)
        m.wPolicy.withUnsafeBufferPointer { wpPtr in
            hidden.withUnsafeBufferPointer { hPtr in
                for g in 0..<goalCount {
                    let rowOffset = g * hiddenDim
                    var sum = m.bPolicy[g]
                    for j in 0..<hiddenDim {
                        sum += wpPtr[rowOffset + j] * hPtr[j]
                    }
                    logits[g] = sum
                }
            }
        }

        var value = m.bValue
        m.wValue.withUnsafeBufferPointer { wvPtr in
            hidden.withUnsafeBufferPointer { hPtr in
                for j in 0..<hiddenDim {
                    value += wvPtr[j] * hPtr[j]
                }
            }
        }

        let probs = Self.softmax(logits, temperature: 1.0)
        return ManagerForwardOutput(hidden: hidden, logits: logits, probabilities: probs, value: value)
    }

    /// Evaluates the Manager state value `V_M(s)` directly.
    public func managerValue(observationFeatures obs: [Float]) -> Float {
        forwardManager(observationFeatures: obs).value
    }

    /// Evaluates the Worker MLP over a list of candidate legal actions conditioned on `goal`.
    /// Precomputes the shared `(obs, goal)` projection once across all `K` legal actions for speed.
    public func forwardWorker(
        observationFeatures obs: [Float],
        goal: ManagerGoal,
        actionFeaturesList: [[Float]],
        computeValue: Bool = true
    ) -> WorkerForwardOutput {
        let a = weights.architecture
        let w = weights.worker
        let hiddenDim = a.workerHiddenDim
        let inputDim = a.workerInputDim
        let obsDim = a.obsDim
        let goalDim = a.goalCount
        let actionDim = a.actionDim
        let prefixDim = obsDim + goalDim
        let goalOH = goal.oneHot()

        let actionCount = actionFeaturesList.count
        var prefix = [Float]()
        prefix.reserveCapacity(prefixDim)
        prefix.append(contentsOf: obs)
        prefix.append(contentsOf: goalOH)

        // Precompute b1[j] + dot(W1[j, 0..<prefixDim], [obs, goalOH]) once for all candidate actions.
        var basePre = [Float](repeating: 0.0, count: hiddenDim)
        w.w1.withUnsafeBufferPointer { w1Ptr in
            prefix.withUnsafeBufferPointer { prePtr in
                for j in 0..<hiddenDim {
                    let rowOffset = j * inputDim
                    var sum = w.b1[j]
                    for i in 0..<prefixDim {
                        sum += w1Ptr[rowOffset + i] * prePtr[i]
                    }
                    basePre[j] = sum
                }
            }
        }

        var inputs: [[Float]] = []
        var hiddens: [[Float]] = []
        if computeValue {
            inputs.reserveCapacity(actionCount)
            hiddens.reserveCapacity(actionCount)
        }
        var logits = [Float](repeating: 0.0, count: actionCount)

        w.w1.withUnsafeBufferPointer { w1Ptr in
            w.wLogit.withUnsafeBufferPointer { wlPtr in
                basePre.withUnsafeBufferPointer { basePtr in
                    for k in 0..<actionCount {
                        let actFeats = actionFeaturesList[k]
                        var h = computeValue ? [Float](repeating: 0.0, count: hiddenDim) : []
                        var logit = w.bLogit
                        actFeats.withUnsafeBufferPointer { actPtr in
                            for j in 0..<hiddenDim {
                                let rowActionOffset = j * inputDim + prefixDim
                                var sum = basePtr[j]
                                for i in 0..<actionDim {
                                    sum += w1Ptr[rowActionOffset + i] * actPtr[i]
                                }
                                let act = sum > 0.0 ? sum : 0.0
                                if computeValue {
                                    h[j] = act
                                }
                                logit += wlPtr[j] * act
                            }
                        }
                        if computeValue {
                            var x = [Float]()
                            x.reserveCapacity(inputDim)
                            x.append(contentsOf: prefix)
                            x.append(contentsOf: actFeats)
                            inputs.append(x)
                            hiddens.append(h)
                        }
                        logits[k] = logit
                    }
                }
            }
        }

        let probs = Self.softmax(logits, temperature: 1.0)

        var valHidden: [Float] = []
        var value: Float = 0.0
        if computeValue {
            let vHiddenDim = a.workerValueHiddenDim
            let vInDim = a.workerValueInputDim
            valHidden = [Float](repeating: 0.0, count: vHiddenDim)
            value = w.bValOut
            w.wVal1.withUnsafeBufferPointer { wv1Ptr in
                w.wValOut.withUnsafeBufferPointer { wvoPtr in
                    prefix.withUnsafeBufferPointer { viPtr in
                        for j in 0..<vHiddenDim {
                            let rowOffset = j * vInDim
                            var sum = w.bVal1[j]
                            for i in 0..<vInDim {
                                sum += wv1Ptr[rowOffset + i] * viPtr[i]
                            }
                            let act = sum > 0.0 ? sum : 0.0
                            valHidden[j] = act
                            value += wvoPtr[j] * act
                        }
                    }
                }
            }
        }

        return WorkerForwardOutput(
            inputs: inputs,
            hiddens: hiddens,
            logits: logits,
            probabilities: probs,
            valueInput: computeValue ? prefix : [],
            valueHidden: valHidden,
            value: value
        )
    }

    // MARK: - Math Utilities

    public static func softmax(_ logits: [Float], temperature: Float = 1.0) -> [Float] {
        guard !logits.isEmpty else { return [] }
        let invTemp: Float = temperature > 1e-6 ? (1.0 / temperature) : 1.0
        var scaled = [Float](repeating: 0.0, count: logits.count)
        var maxVal = -Float.infinity
        for i in 0..<logits.count {
            let v = logits[i] * invTemp
            scaled[i] = v
            if v > maxVal { maxVal = v }
        }
        var sum: Float = 0.0
        var probs = [Float](repeating: 0.0, count: logits.count)
        for i in 0..<logits.count {
            let e = exp(scaled[i] - maxVal)
            probs[i] = e
            sum += e
        }
        if sum > 0.0 && sum.isFinite {
            let invSum = 1.0 / sum
            for i in 0..<probs.count {
                probs[i] *= invSum
            }
        } else {
            let uniform = 1.0 / Float(logits.count)
            for i in 0..<probs.count {
                probs[i] = uniform
            }
        }
        return probs
    }

    public static func argmax(_ values: [Float]) -> Int {
        guard !values.isEmpty else { return 0 }
        var bestIdx = 0
        var bestVal = values[0]
        for i in 1..<values.count {
            if values[i] > bestVal {
                bestVal = values[i]
                bestIdx = i
            }
        }
        return bestIdx
    }

    public static func sampleCategorical(_ probs: [Float], using rng: inout SeededRNG) -> Int {
        guard !probs.isEmpty else { return 0 }
        let u = Float(rng.next() & 0x00FF_FFFF) / Float(0x0100_0000)
        var cumulative: Float = 0.0
        for i in 0..<probs.count {
            cumulative += probs[i]
            if u < cumulative {
                return i
            }
        }
        return probs.count - 1
    }
}
