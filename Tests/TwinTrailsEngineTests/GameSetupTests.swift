import Testing
@testable import TwinTrailsEngine

@Suite("Game Setup Tests")
struct GameSetupTests {
    @Test func standardMatchInitializesAllComponentsAccurately() {
        let config = MatchConfiguration(
            purpleName: "Aiko",
            greenName: "Kenji",
            compassPlayer: .purple,
            waveTileMode: .random,
            seed: 42
        )
        let state = GameState.newMatch(configuration: config)

        #expect(state.activePlayer == .purple)
        #expect(state.phase == .awaitingRoll(activePlayer: .purple))
        #expect(state.boutiques.count == 8)
        #expect(state.wareBag.count == 26)
        #expect(state.wareBag.filter { $0 == .kimono }.count == 5)
        #expect(state.wareBag.filter { $0 == .pottery }.count == 6)
        #expect(state.wareBag.filter { $0 == .doll }.count == 7)
        #expect(state.wareBag.filter { $0 == .fan }.count == 8)

        #expect(state.waveTiles.count == 3)
        #expect(state.waveTiles.allSatisfy { $0.owner == .board })
        #expect(state.hotSpringOwner == .board)
        #expect(state.bankGoldSlabsRemaining == 12)

        // Per-player mats
        for color in PlayerColor.allCases {
            let p = state.player(color)
            #expect(p.templeTrack == 1)
            #expect(p.gardenTrack == 1)
            #expect(p.coins == 0)
            #expect(p.wares.isEmpty)
            #expect(p.goldSlabs == 0)
            #expect(p.paintingTiles.count == 10)
            #expect(p.paintingTiles.allSatisfy { $0.state == .faceDown })
        }

        // Purple painting set: 3 Moon, 3 Waterfall, 2 Mountain, 2 Bamboo
        #expect(state.purple.paintingTiles.filter { $0.landscape == .moon }.count == 3)
        #expect(state.purple.paintingTiles.filter { $0.landscape == .waterfall }.count == 3)
        #expect(state.purple.paintingTiles.filter { $0.landscape == .mountain }.count == 2)
        #expect(state.purple.paintingTiles.filter { $0.landscape == .bamboo }.count == 2)

        // Green painting set: 2 Moon, 2 Waterfall, 3 Mountain, 3 Bamboo
        #expect(state.green.paintingTiles.filter { $0.landscape == .moon }.count == 2)
        #expect(state.green.paintingTiles.filter { $0.landscape == .waterfall }.count == 2)
        #expect(state.green.paintingTiles.filter { $0.landscape == .mountain }.count == 3)
        #expect(state.green.paintingTiles.filter { $0.landscape == .bamboo }.count == 3)
    }

    @Test func disabledWaveModeLeavesWaveSlotsEmpty() {
        let config = MatchConfiguration(compassPlayer: .green, waveTileMode: .disabled, seed: 99)
        let state = GameState.newMatch(configuration: config)

        #expect(state.waveTiles.isEmpty)
        #expect(state.activePlayer == .green)
        #expect(state.phase == .awaitingRoll(activePlayer: .green))
    }

    @Test func manualWaveModeSetsExactConfiguredSides() {
        let config = MatchConfiguration(
            waveTileMode: .manual(pilgrim: .sideB, merchant: .sideA, artist: .sideB),
            seed: 7
        )
        let state = GameState.newMatch(configuration: config)

        #expect(state.waveTiles.count == 3)
        #expect(state.waveTiles.first(where: { $0.kind == .pilgrim })?.power == .hastyPilgrim)
        #expect(state.waveTiles.first(where: { $0.kind == .merchant })?.power == .craftyMerchant)
        #expect(state.waveTiles.first(where: { $0.kind == .artist })?.power == .inspiredArtist)
    }

    @Test func seededMatchCreationIsDeterministic() {
        let config = MatchConfiguration(waveTileMode: .random, seed: 123456)
        let a = GameState.newMatch(configuration: config)
        let b = GameState.newMatch(configuration: config)
        #expect(a == b)
    }
}
