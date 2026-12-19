import Foundation
import TwinTrailsAI

/// Accumulated gradients matching `HRLWeights` shapes.
struct HRLGradients {
    // Manager gradients
    var mW1: [Float]
    var mB1: [Float]
    var mWPolicy: [Float]
    var mBPolicy: [Float]
    var mWValue: [Float]
    var mBValue: Float

    // Worker gradients
    var wW1: [Float]
    var wB1: [Float]
    var wWLogit: [Float]
    var wBLogit: Float
    var wWVal1: [Float]
    var wBVal1: [Float]
    var wWValOut: [Float]
    var wBValOut: Float

    init(architecture a: HRLArchitectureSpec) {
        self.mW1 = [Float](repeating: 0, count: a.managerHiddenDim * a.obsDim)
        self.mB1 = [Float](repeating: 0, count: a.managerHiddenDim)
        self.mWPolicy = [Float](repeating: 0, count: a.goalCount * a.managerHiddenDim)
        self.mBPolicy = [Float](repeating: 0, count: a.goalCount)
        self.mWValue = [Float](repeating: 0, count: a.managerHiddenDim)
        self.mBValue = 0

        self.wW1 = [Float](repeating: 0, count: a.workerHiddenDim * a.workerInputDim)
        self.wB1 = [Float](repeating: 0, count: a.workerHiddenDim)
        self.wWLogit = [Float](repeating: 0, count: a.workerHiddenDim)
        self.wBLogit = 0
        self.wWVal1 = [Float](repeating: 0, count: a.workerValueHiddenDim * a.workerValueInputDim)
        self.wBVal1 = [Float](repeating: 0, count: a.workerValueHiddenDim)
        self.wWValOut = [Float](repeating: 0, count: a.workerValueHiddenDim)
        self.wBValOut = 0
    }

    mutating func zeroManager() {
        for i in mW1.indices { mW1[i] = 0 }
        for i in mB1.indices { mB1[i] = 0 }
        for i in mWPolicy.indices { mWPolicy[i] = 0 }
        for i in mBPolicy.indices { mBPolicy[i] = 0 }
        for i in mWValue.indices { mWValue[i] = 0 }
        mBValue = 0
    }

    mutating func zeroWorker() {
        for i in wW1.indices { wW1[i] = 0 }
        for i in wB1.indices { wB1[i] = 0 }
        for i in wWLogit.indices { wWLogit[i] = 0 }
        wBLogit = 0
        for i in wWVal1.indices { wWVal1[i] = 0 }
        for i in wBVal1.indices { wBVal1[i] = 0 }
        for i in wWValOut.indices { wWValOut[i] = 0 }
        wBValOut = 0
    }

    /// Accumulates Manager A2C gradients (policy + value + entropy) for a single turn transition.
    mutating func accumulateManager(
        network: HRLNetwork,
        obsFeatures: [Float],
        chosenGoalIndex: Int,
        advantage: Float,
        targetReturn: Float,
        valueCoef: Float,
        entropyCoef: Float,
        scale: Float
    ) {
        let a = network.weights.architecture
        let m = network.weights.manager
        let hiddenDim = a.managerHiddenDim
        let obsDim = a.obsDim
        let goalCount = a.goalCount

        let out = network.forwardManager(observationFeatures: obsFeatures)
        let probs = out.probabilities

        // Entropy H(p) = -sum_g p_g * log(p_g)
        var entropy: Float = 0
        for g in 0..<goalCount {
            let p = max(probs[g], 1e-7)
            entropy -= p * log(p)
        }

        // dL/dz_g for policy + entropy
        var dLogit = [Float](repeating: 0, count: goalCount)
        for g in 0..<goalCount {
            let p = probs[g]
            let indicator: Float = (g == chosenGoalIndex) ? 1.0 : 0.0
            let policyGrad = advantage * (p - indicator)
            let entGrad = entropyCoef * p * (log(max(p, 1e-7)) + entropy)
            dLogit[g] = (policyGrad + entGrad) * scale
        }

        // Value loss gradient: 0.5 * valueCoef * (V - R)^2 -> valueCoef * (V - R)
        let dValue = valueCoef * (out.value - targetReturn) * scale

        // Backprop into wPolicy, bPolicy, wValue, bValue, and hidden
        var dHidden = [Float](repeating: 0, count: hiddenDim)

        for g in 0..<goalCount {
            let dz = dLogit[g]
            mBPolicy[g] += dz
            let rowOff = g * hiddenDim
            for j in 0..<hiddenDim {
                mWPolicy[rowOff + j] += dz * out.hidden[j]
                dHidden[j] += dz * m.wPolicy[rowOff + j]
            }
        }

        mBValue += dValue
        for j in 0..<hiddenDim {
            mWValue[j] += dValue * out.hidden[j]
            dHidden[j] += dValue * m.wValue[j]
        }

        // ReLU + first layer
        obsFeatures.withUnsafeBufferPointer { obsPtr in
            for j in 0..<hiddenDim where out.hidden[j] > 0.0 {
                let dPre = dHidden[j]
                mB1[j] += dPre
                let rowOff = j * obsDim
                for i in 0..<obsDim {
                    mW1[rowOff + i] += dPre * obsPtr[i]
                }
            }
        }
    }

    /// Accumulates Worker A2C gradients (variable-action softmax policy + value + entropy) for a single decision step.
    mutating func accumulateWorker(
        network: HRLNetwork,
        obsFeatures: [Float],
        goal: ManagerGoal,
        actionFeaturesList: [[Float]],
        chosenActionIndex: Int,
        advantage: Float,
        targetReturn: Float,
        valueCoef: Float,
        entropyCoef: Float,
        scale: Float
    ) {
        let a = network.weights.architecture
        let w = network.weights.worker
        let hiddenDim = a.workerHiddenDim
        let inputDim = a.workerInputDim
        let actionCount = actionFeaturesList.count
        guard actionCount > 0, chosenActionIndex >= 0, chosenActionIndex < actionCount else { return }

        let out = network.forwardWorker(
            observationFeatures: obsFeatures,
            goal: goal,
            actionFeaturesList: actionFeaturesList,
            computeValue: true
        )

        // Policy + entropy update only when there is an actual choice (> 1 legal action).
        if actionCount > 1 {
            let probs = out.probabilities
            var entropy: Float = 0
            for k in 0..<actionCount {
                let p = max(probs[k], 1e-7)
                entropy -= p * log(p)
            }

            var dLogits = [Float](repeating: 0, count: actionCount)
            for k in 0..<actionCount {
                let p = probs[k]
                let indicator: Float = (k == chosenActionIndex) ? 1.0 : 0.0
                let policyGrad = advantage * (p - indicator)
                let entGrad = entropyCoef * p * (log(max(p, 1e-7)) + entropy)
                dLogits[k] = (policyGrad + entGrad) * scale
            }

            for k in 0..<actionCount {
                let dz = dLogits[k]
                if abs(dz) < 1e-10 { continue }
                wBLogit += dz
                let h = out.hiddens[k]
                let x = out.inputs[k]

                x.withUnsafeBufferPointer { xPtr in
                    for j in 0..<hiddenDim {
                        let hj = h[j]
                        if hj > 0.0 {
                            wWLogit[j] += dz * hj
                            let dPre = dz * w.wLogit[j]
                            wB1[j] += dPre
                            let rowOff = j * inputDim
                            for i in 0..<inputDim {
                                wW1[rowOff + i] += dPre * xPtr[i]
                            }
                        }
                    }
                }
            }
        }

        // Worker value critic update
        let vHiddenDim = a.workerValueHiddenDim
        let vInDim = a.workerValueInputDim
        let dVal = valueCoef * (out.value - targetReturn) * scale
        wBValOut += dVal

        out.valueInput.withUnsafeBufferPointer { viPtr in
            for j in 0..<vHiddenDim {
                let hj = out.valueHidden[j]
                if hj > 0.0 {
                    wWValOut[j] += dVal * hj
                    let dPre = dVal * w.wValOut[j]
                    wBVal1[j] += dPre
                    let rowOff = j * vInDim
                    for i in 0..<vInDim {
                        wWVal1[rowOff + i] += dPre * viPtr[i]
                    }
                }
            }
        }
    }

    mutating func clipManager(maxNorm: Float) {
        var sqSum: Float = mBValue * mBValue
        for v in mW1 { sqSum += v * v }
        for v in mB1 { sqSum += v * v }
        for v in mWPolicy { sqSum += v * v }
        for v in mBPolicy { sqSum += v * v }
        for v in mWValue { sqSum += v * v }
        let norm = sqrt(sqSum)
        guard norm > maxNorm && norm.isFinite else { return }
        let c = maxNorm / norm
        for i in mW1.indices { mW1[i] *= c }
        for i in mB1.indices { mB1[i] *= c }
        for i in mWPolicy.indices { mWPolicy[i] *= c }
        for i in mBPolicy.indices { mBPolicy[i] *= c }
        for i in mWValue.indices { mWValue[i] *= c }
        mBValue *= c
    }

    mutating func clipWorker(maxNorm: Float) {
        var sqSum: Float = wBLogit * wBLogit + wBValOut * wBValOut
        for v in wW1 { sqSum += v * v }
        for v in wB1 { sqSum += v * v }
        for v in wWLogit { sqSum += v * v }
        for v in wWVal1 { sqSum += v * v }
        for v in wBVal1 { sqSum += v * v }
        for v in wWValOut { sqSum += v * v }
        let norm = sqrt(sqSum)
        guard norm > maxNorm && norm.isFinite else { return }
        let c = maxNorm / norm
        for i in wW1.indices { wW1[i] *= c }
        for i in wB1.indices { wB1[i] *= c }
        for i in wWLogit.indices { wWLogit[i] *= c }
        wBLogit *= c
        for i in wWVal1.indices { wWVal1[i] *= c }
        for i in wBVal1.indices { wBVal1[i] *= c }
        for i in wWValOut.indices { wWValOut[i] *= c }
        wBValOut *= c
    }
}

/// Separate Adam moment state for Manager and Worker parameter groups.
struct HRLAdamOptimizer {
    private let beta1: Float = 0.9
    private let beta2: Float = 0.999
    private let eps: Float = 1e-8
    private let weightDecay: Float = 1e-4

    private var managerStep: Int = 0
    private var workerStep: Int = 0

    // Manager moments
    private var mMW1: [Float], vMW1: [Float]
    private var mMB1: [Float], vMB1: [Float]
    private var mMWPolicy: [Float], vMWPolicy: [Float]
    private var mMBPolicy: [Float], vMBPolicy: [Float]
    private var mMWValue: [Float], vMWValue: [Float]
    private var mMBValue: Float = 0, vMBValue: Float = 0

    // Worker moments
    private var mWW1: [Float], vWW1: [Float]
    private var mWB1: [Float], vWB1: [Float]
    private var mWWLogit: [Float], vWWLogit: [Float]
    private var mWBLogit: Float = 0, vWBLogit: Float = 0
    private var mWWVal1: [Float], vWWVal1: [Float]
    private var mWBVal1: [Float], vWBVal1: [Float]
    private var mWWValOut: [Float], vWWValOut: [Float]
    private var mWBValOut: Float = 0, vWBValOut: Float = 0

    init(architecture a: HRLArchitectureSpec) {
        mMW1 = [Float](repeating: 0, count: a.managerHiddenDim * a.obsDim)
        vMW1 = [Float](repeating: 0, count: a.managerHiddenDim * a.obsDim)
        mMB1 = [Float](repeating: 0, count: a.managerHiddenDim)
        vMB1 = [Float](repeating: 0, count: a.managerHiddenDim)
        mMWPolicy = [Float](repeating: 0, count: a.goalCount * a.managerHiddenDim)
        vMWPolicy = [Float](repeating: 0, count: a.goalCount * a.managerHiddenDim)
        mMBPolicy = [Float](repeating: 0, count: a.goalCount)
        vMBPolicy = [Float](repeating: 0, count: a.goalCount)
        mMWValue = [Float](repeating: 0, count: a.managerHiddenDim)
        vMWValue = [Float](repeating: 0, count: a.managerHiddenDim)

        mWW1 = [Float](repeating: 0, count: a.workerHiddenDim * a.workerInputDim)
        vWW1 = [Float](repeating: 0, count: a.workerHiddenDim * a.workerInputDim)
        mWB1 = [Float](repeating: 0, count: a.workerHiddenDim)
        vWB1 = [Float](repeating: 0, count: a.workerHiddenDim)
        mWWLogit = [Float](repeating: 0, count: a.workerHiddenDim)
        vWWLogit = [Float](repeating: 0, count: a.workerHiddenDim)
        mWWVal1 = [Float](repeating: 0, count: a.workerValueHiddenDim * a.workerValueInputDim)
        vWWVal1 = [Float](repeating: 0, count: a.workerValueHiddenDim * a.workerValueInputDim)
        mWBVal1 = [Float](repeating: 0, count: a.workerValueHiddenDim)
        vWBVal1 = [Float](repeating: 0, count: a.workerValueHiddenDim)
        mWWValOut = [Float](repeating: 0, count: a.workerValueHiddenDim)
        vWWValOut = [Float](repeating: 0, count: a.workerValueHiddenDim)
    }

    mutating func stepManager(weights: inout HRLWeights, grads: HRLGradients, lr: Float) {
        managerStep += 1
        let bc1 = 1.0 - pow(beta1, Float(managerStep))
        let bc2 = 1.0 - pow(beta2, Float(managerStep))
        updateArray(&weights.manager.w1, grads.mW1, &mMW1, &vMW1, lr: lr, bc1: bc1, bc2: bc2, decay: weightDecay)
        updateArray(&weights.manager.b1, grads.mB1, &mMB1, &vMB1, lr: lr, bc1: bc1, bc2: bc2, decay: 0)
        updateArray(&weights.manager.wPolicy, grads.mWPolicy, &mMWPolicy, &vMWPolicy, lr: lr, bc1: bc1, bc2: bc2, decay: weightDecay)
        updateArray(&weights.manager.bPolicy, grads.mBPolicy, &mMBPolicy, &vMBPolicy, lr: lr, bc1: bc1, bc2: bc2, decay: 0)
        updateArray(&weights.manager.wValue, grads.mWValue, &mMWValue, &vMWValue, lr: lr, bc1: bc1, bc2: bc2, decay: weightDecay)
        updateScalar(&weights.manager.bValue, grads.mBValue, &mMBValue, &vMBValue, lr: lr, bc1: bc1, bc2: bc2)
    }

    mutating func stepWorker(weights: inout HRLWeights, grads: HRLGradients, lr: Float) {
        workerStep += 1
        let bc1 = 1.0 - pow(beta1, Float(workerStep))
        let bc2 = 1.0 - pow(beta2, Float(workerStep))
        updateArray(&weights.worker.w1, grads.wW1, &mWW1, &vWW1, lr: lr, bc1: bc1, bc2: bc2, decay: weightDecay)
        updateArray(&weights.worker.b1, grads.wB1, &mWB1, &vWB1, lr: lr, bc1: bc1, bc2: bc2, decay: 0)
        updateArray(&weights.worker.wLogit, grads.wWLogit, &mWWLogit, &vWWLogit, lr: lr, bc1: bc1, bc2: bc2, decay: weightDecay)
        updateScalar(&weights.worker.bLogit, grads.wBLogit, &mWBLogit, &vWBLogit, lr: lr, bc1: bc1, bc2: bc2)
        updateArray(&weights.worker.wVal1, grads.wWVal1, &mWWVal1, &vWWVal1, lr: lr, bc1: bc1, bc2: bc2, decay: weightDecay)
        updateArray(&weights.worker.bVal1, grads.wBVal1, &mWBVal1, &vWBVal1, lr: lr, bc1: bc1, bc2: bc2, decay: 0)
        updateArray(&weights.worker.wValOut, grads.wWValOut, &mWWValOut, &vWWValOut, lr: lr, bc1: bc1, bc2: bc2, decay: weightDecay)
        updateScalar(&weights.worker.bValOut, grads.wBValOut, &mWBValOut, &vWBValOut, lr: lr, bc1: bc1, bc2: bc2)
    }

    private func updateArray(
        _ params: inout [Float],
        _ grads: [Float],
        _ m: inout [Float],
        _ v: inout [Float],
        lr: Float,
        bc1: Float,
        bc2: Float,
        decay: Float
    ) {
        let b1 = beta1
        let b2 = beta2
        let oneMinusB1 = 1.0 - b1
        let oneMinusB2 = 1.0 - b2
        let e = eps
        for i in params.indices {
            let g = grads[i] + decay * params[i]
            if !g.isFinite { continue }
            let mi = b1 * m[i] + oneMinusB1 * g
            let vi = b2 * v[i] + oneMinusB2 * g * g
            m[i] = mi
            v[i] = vi
            let mHat = mi / bc1
            let vHat = vi / bc2
            params[i] -= lr * mHat / (sqrt(vHat) + e)
        }
    }

    private func updateScalar(
        _ param: inout Float,
        _ grad: Float,
        _ m: inout Float,
        _ v: inout Float,
        lr: Float,
        bc1: Float,
        bc2: Float
    ) {
        guard grad.isFinite else { return }
        m = beta1 * m + (1.0 - beta1) * grad
        v = beta2 * v + (1.0 - beta2) * grad * grad
        let mHat = m / bc1
        let vHat = v / bc2
        param -= lr * mHat / (sqrt(vHat) + eps)
    }
}
