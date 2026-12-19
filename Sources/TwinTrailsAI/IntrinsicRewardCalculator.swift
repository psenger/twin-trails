import Foundation
import TwinTrailsEngine

/// Computes deterministic intrinsic (Worker) and extrinsic (Manager) rewards for Twin Trails HRL.
public enum IntrinsicRewardCalculator {
    /// Computes the goal-conditioned intrinsic reward for a transition `(before -> after)`
    /// from the perspective of `actor` pursuing `goal`.
    public static func intrinsicReward(
        from before: GameState,
        to after: GameState,
        actor: PlayerColor,
        goal: ManagerGoal
    ) -> Float {
        let obsBefore = ObservationEncoder.observe(state: before, for: actor)
        let obsAfter = ObservationEncoder.observe(state: after, for: actor)
        return intrinsicReward(from: obsBefore, to: obsAfter, goal: goal)
    }

    /// Computes the goal-conditioned intrinsic reward strictly from before/after fair observations
    /// (both taken from the acting player's perspective).
    public static func intrinsicReward(
        from before: PlayerObservation,
        to after: PlayerObservation,
        goal: ManagerGoal
    ) -> Float {
        let meBefore = before.selfState
        let meAfter = after.selfState
        let oppBefore = before.opponentState
        let oppAfter = after.opponentState

        let vpDelta = Float(meAfter.score.total - meBefore.score.total)
        let oppVPDelta = Float(oppAfter.score.total - oppBefore.score.total)

        switch goal {
        case .pushFaith:
            let templeDelta = max(0, meAfter.templeTrack - meBefore.templeTrack)
            let gardenDelta = max(0, meAfter.gardenTrack - meBefore.gardenTrack)
            let faithVPDelta = max(0, meAfter.score.faith - meBefore.score.faith)
            let goalSignal = Float(templeDelta + gardenDelta) * 1.4 + Float(faithVPDelta) * 0.45
            return goalSignal + 0.25 * vpDelta

        case .pushCommerce:
            let slabDelta = max(0, meAfter.goldSlabs - meBefore.goldSlabs)
            let commerceVPDelta = max(0, meAfter.score.commerce - meBefore.score.commerce)
            let rawCoinDelta = meAfter.coins - meBefore.coins
            // Coins spent on gold slabs still represent earned commerce value.
            let effectiveCoinsEarned = max(0, rawCoinDelta + slabDelta * BoardTopology.coinsPerGoldSlab)

            // Value newly acquired wares by their best available boutique price.
            var wareGainScore: Float = 0.0
            for ware in WareType.allCases {
                let countBefore = meBefore.wares.filter { $0 == ware }.count
                let countAfter = meAfter.wares.filter { $0 == ware }.count
                let gained = countAfter - countBefore
                if gained > 0 {
                    let bestPrice = after.boutiques.filter { $0.ware == ware }.map(\.value).max() ?? 2
                    wareGainScore += Float(gained * bestPrice) * 0.35
                }
            }

            let goalSignal = wareGainScore
                + Float(effectiveCoinsEarned) * 0.25
                + Float(slabDelta) * 2.0
                + Float(commerceVPDelta) * 0.4
            return goalSignal + 0.25 * vpDelta

        case .pushCulture:
            let revealedBefore = meBefore.faceUpCount + meBefore.giftedCount
            let revealedAfter = meAfter.faceUpCount + meAfter.giftedCount
            let newlyFlipped = max(0, revealedAfter - revealedBefore)
            let newlyGifted = max(0, meAfter.giftedCount - meBefore.giftedCount)
            let cultureVPDelta = max(0, meAfter.score.culture - meBefore.score.culture)
            let goalSignal = Float(newlyFlipped) * 0.9
                + Float(newlyGifted) * 1.8
                + Float(cultureVPDelta) * 0.45
            return goalSignal + 0.25 * vpDelta

        case .contestBoard:
            let myWavesBefore = before.waveTiles.filter { $0.owner == .player(before.perspective) }.count
            let myWavesAfter = after.waveTiles.filter { $0.owner == .player(after.perspective) }.count
            let oppWavesBefore = before.waveTiles.filter { $0.owner == .player(before.perspective.opponent) }.count
            let oppWavesAfter = after.waveTiles.filter { $0.owner == .player(after.perspective.opponent) }.count

            let gainedWaves = max(0, myWavesAfter - myWavesBefore)
            let stoleWaves = max(0, oppWavesBefore - oppWavesAfter)

            let gainedHotSpring: Float = (before.hotSpringOwner != .player(before.perspective) && after.hotSpringOwner == .player(after.perspective)) ? 1.0 : 0.0
            let stoleHotSpring: Float = (before.hotSpringOwner == .player(before.perspective.opponent) && after.hotSpringOwner == .player(after.perspective)) ? 1.0 : 0.0
            let spentHotSpring: Float = (before.hotSpringOwner == .player(before.perspective) && after.hotSpringOwner == .board) ? 1.0 : 0.0

            let marginDelta = vpDelta - 0.5 * oppVPDelta
            let goalSignal = Float(gainedWaves) * 2.2
                + Float(stoleWaves) * 1.6
                + gainedHotSpring * 2.0
                + stoleHotSpring * 1.2
                + spentHotSpring * 1.2
            return goalSignal + 0.30 * marginDelta
        }
    }

    /// Computes extrinsic turn-level reward for the Manager based on VP margin change over a turn.
    public static func extrinsicTurnReward(
        startObservation: PlayerObservation,
        endObservation: PlayerObservation
    ) -> Float {
        let startMargin = startObservation.selfState.score.total - startObservation.opponentState.score.total
        let endMargin = endObservation.selfState.score.total - endObservation.opponentState.score.total
        let marginDelta = Float(endMargin - startMargin)
        return marginDelta / 10.0
    }

    /// Computes terminal outcome reward for a player given the match's `FinalScoreSummary`.
    public static func terminalOutcomeReward(
        summary: FinalScoreSummary,
        for player: PlayerColor
    ) -> Float {
        let myScore = player == .purple ? summary.purple.total : summary.green.total
        let oppScore = player == .purple ? summary.green.total : summary.purple.total
        let baseOutcome: Float
        if summary.winner == player {
            baseOutcome = 1.0
        } else if summary.winner == nil {
            baseOutcome = 0.0
        } else {
            baseOutcome = -1.0
        }
        let marginBonus = min(max(Float(myScore - oppScore) / 40.0, -0.5), 0.5)
        return baseOutcome + marginBonus
    }
}
