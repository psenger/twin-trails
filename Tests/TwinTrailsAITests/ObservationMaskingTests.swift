import Foundation
import Testing
import TwinTrailsEngine
@testable import TwinTrailsAI

@Suite("Observation Masking Tests")
struct ObservationMaskingTests {
    @Test func masksHiddenRNGWareBagOrderAndFaceDownPaintings() throws {
        let stateA = GameState.newMatch(configuration: MatchConfiguration(waveTileMode: .random, seed: 101))
        var stateB = stateA

        // Mutate ONLY hidden information in stateB:
        // 1) Different RNG internal state
        stateB.rng = SeededRNG(seed: 999_999)
        // 2) Reversed wareBag draw order (same multiset of wares!)
        stateB.wareBag.reverse()
        // 3) Permuted face-down painting tile landscapes (all still face-down!)
        stateB.purple.paintingTiles = stateB.purple.paintingTiles.enumerated().map { idx, tile in
            let reversedLandscape = stateA.purple.paintingTiles[stateA.purple.paintingTiles.count - 1 - idx].landscape
            return PaintingTile(id: tile.id, landscape: reversedLandscape, state: .faceDown)
        }
        stateB.green.paintingTiles = stateB.green.paintingTiles.enumerated().map { idx, tile in
            let reversedLandscape = stateA.green.paintingTiles[stateA.green.paintingTiles.count - 1 - idx].landscape
            return PaintingTile(id: tile.id, landscape: reversedLandscape, state: .faceDown)
        }

        let obsA = ObservationEncoder.observe(state: stateA, for: .purple)
        let obsB = ObservationEncoder.observe(state: stateB, for: .purple)

        // Observations and encoded features MUST be identical because no public info changed.
        #expect(obsA == obsB)
        #expect(ObservationEncoder.encodeFeatures(obsA) == ObservationEncoder.encodeFeatures(obsB))

        // Every face-down painting tile must have landscape == nil.
        #expect(obsA.selfState.paintingTiles.allSatisfy { $0.state == .faceDown && $0.landscape == nil })
        #expect(obsA.opponentState.paintingTiles.allSatisfy { $0.state == .faceDown && $0.landscape == nil })

        // Ware bag totals and per-type counts match initial counts without exposing draw order.
        #expect(obsA.wareBagRemainingCount == 26)
        #expect(obsA.wareBagCounts.total == 26)
        #expect(obsA.wareBagCounts.kimono == 5)
        #expect(obsA.wareBagCounts.pottery == 6)
        #expect(obsA.wareBagCounts.doll == 7)
        #expect(obsA.wareBagCounts.fan == 8)

        // Encoded JSON must not contain "rng" or an ordered "wareBag" array.
        let encoded = try JSONEncoder().encode(obsA)
        let jsonString = try #require(String(data: encoded, encoding: .utf8))
        #expect(!jsonString.contains("\"rng\""))
        #expect(!jsonString.contains("\"wareBag\""))
    }

    @Test func revealsFaceUpAndGiftedPaintingsAndHidesOpponentDrawnWares() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(waveTileMode: .disabled, seed: 77))
        state.purple.paintingTiles[0].state = .gifted
        state.purple.paintingTiles[1].state = .faceUp
        state.purple.paintingTiles[2].state = .faceDown

        // Put Purple into mountainTownKeepWares with 2 drawn wares removed from wareBag
        let drawn: [WareType] = [.kimono, .fan]
        if let idx1 = state.wareBag.firstIndex(of: .kimono) { state.wareBag.remove(at: idx1) }
        if let idx2 = state.wareBag.firstIndex(of: .fan) { state.wareBag.remove(at: idx2) }
        state.phase = .awaitingSpaceAction(
            actingPlayer: .purple,
            pending: .mountainTownKeepWares(mountainTownID: 0, drawnWares: drawn, maxKeep: 2),
            die: CharacterDie(character: .merchant, value: 1, isUsed: true),
            isHotSpringRepeat: false
        )

        let purpleObs = ObservationEncoder.observe(state: state, for: .purple)
        #expect(purpleObs.selfState.paintingTiles[0].landscape == state.purple.paintingTiles[0].landscape)
        #expect(purpleObs.selfState.paintingTiles[1].landscape == state.purple.paintingTiles[1].landscape)
        #expect(purpleObs.selfState.paintingTiles[2].landscape == nil)

        if case .awaitingSpaceAction(_, .mountainTownKeepWares(_, let visibleDrawn, let count, _), _, _) = purpleObs.phase {
            #expect(visibleDrawn == drawn)
            #expect(count == 2)
        } else {
            Issue.record("Expected mountainTownKeepWares in Purple observation")
        }
        // Purple sees actual bag minus drawn wares
        #expect(purpleObs.wareBagCounts.kimono == 4)
        #expect(purpleObs.wareBagCounts.fan == 7)

        // Opponent (Green) must NOT see which wares Purple drew!
        let greenObs = ObservationEncoder.observe(state: state, for: .green)
        if case .awaitingSpaceAction(_, .mountainTownKeepWares(_, let visibleDrawn, let count, _), _, _) = greenObs.phase {
            #expect(visibleDrawn == nil)
            #expect(count == 2)
        } else {
            Issue.record("Expected mountainTownKeepWares in Green observation")
        }
        // Green's deduced counts include Purple's unrevealed drawn wares so Green cannot deduce them.
        #expect(greenObs.wareBagCounts.kimono == 5)
        #expect(greenObs.wareBagCounts.fan == 8)
    }

    @Test func featureVectorHasFixedDimensionAndFiniteValuesAcrossAllWaveModes() {
        let modes: [WaveTileMode] = [
            .disabled,
            .random,
            .manual(pilgrim: .sideA, merchant: .sideB, artist: .sideA)
        ]
        for mode in modes {
            let state = GameState.newMatch(configuration: MatchConfiguration(waveTileMode: mode, seed: 42))
            let obs = ObservationEncoder.observe(state: state)
            let features = ObservationEncoder.encodeFeatures(obs)
            #expect(features.count == ObservationEncoder.featureDimension)
            #expect(features.allSatisfy { $0.isFinite })
        }
    }
}
