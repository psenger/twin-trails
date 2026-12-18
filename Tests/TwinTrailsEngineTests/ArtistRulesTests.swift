import Testing
@testable import TwinTrailsEngine

@Suite("Artist Rules Tests")
struct ArtistRulesTests {
    @Test func artistPaintCountsBorderingAndSameRegionMeeplesAndFlipsInReadingOrder() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(
            waveTileMode: .manual(pilgrim: .sideA, merchant: .sideA, artist: .sideA),
            seed: 30
        ))
        // Move Purple Artist to R1 (Misty Falls)
        // Put opponent Artist in R1 (+1)
        // Put Purple Merchant at M0 (borders [0,1,7] -> +1)
        // Put Green Merchant at M1 (borders [1,2,6,7] -> +1)
        // Put Purple Pilgrim at S3 (borders [1] -> +1)
        // Put Green Pilgrim at S12 (borders [4] -> +0)
        // Give Purple Proficient Artist (+1)
        // Total = 5 flips!
        state.purple.artistRegionID = 0
        state.green.artistRegionID = 1
        state.purple.merchantNodeID = .mountainTown(0)
        state.green.merchantNodeID = .mountainTown(1)
        state.purple.pilgrimNodeID = 3
        state.green.pilgrimNodeID = 12
        state.waveTiles[2].owner = .player(.purple) // Proficient Artist

        state.phase = .awaitingDestination(actingPlayer: .purple, die: CharacterDie(character: .artist, value: 1, isUsed: true), isHotSpringRepeat: false)
        state = try GameReducer.apply(.moveArtist(path: [0, 1]), to: state)
        state = try GameReducer.apply(.artistPaint, to: state)

        for i in 0..<5 {
            #expect(state.purple.paintingTiles[i].state == .faceUp)
        }
        for i in 5..<10 {
            #expect(state.purple.paintingTiles[i].state == .faceDown)
        }
    }

    @Test func standardArtistGiftOnlyMatchesFirstFaceUpTileAndDestinationRegion() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(waveTileMode: .disabled, seed: 31))
        state.purple.artistRegionID = 0
        // Set tiles 0 and 1 face up: tile 0 = Waterfall (matches R1), tile 1 = Waterfall
        state.purple.paintingTiles[0] = PaintingTile(id: 0, landscape: .waterfall, state: .faceUp)
        state.purple.paintingTiles[1] = PaintingTile(id: 1, landscape: .waterfall, state: .faceUp)

        state.phase = .awaitingDestination(actingPlayer: .purple, die: CharacterDie(character: .artist, value: 1, isUsed: true), isHotSpringRepeat: false)
        state = try GameReducer.apply(.moveArtist(path: [0, 1]), to: state) // R1 is Waterfall

        let legal = LegalActionGenerator.legalActions(in: state)
        #expect(legal.contains(.artistGift(count: 1)))
        #expect(!legal.contains(.artistGift(count: 2)))

        state = try GameReducer.apply(.artistGift(count: 1), to: state)
        #expect(state.purple.paintingTiles[0].state == .gifted)
        #expect(state.purple.paintingTiles[1].state == .faceUp)
        #expect(state.purple.culturePoints == 1)
    }

    @Test func inspiredArtistGiftsSequentiallyAcrossVisitedRegionsUpToOnePerRegion() throws {
        var state = GameState.newMatch(configuration: MatchConfiguration(
            waveTileMode: .manual(pilgrim: .sideA, merchant: .sideA, artist: .sideB),
            seed: 32
        ))
        state.waveTiles[2].owner = .player(.purple) // Inspired Artist
        state.purple.artistRegionID = 0 // R0 = Mountain
        // Move path: R0 (Mountain) -> R1 (Waterfall) -> R2 (Bamboo) (die = 2)
        // Face-up tiles in reading order: [Bamboo, Mountain, Waterfall, Mountain]
        // First 3 match 1 per visited region; 4th needs a second Mountain (not visited) -> maxGifts = 3!
        state.purple.paintingTiles[0] = PaintingTile(id: 0, landscape: .bamboo, state: .faceUp)
        state.purple.paintingTiles[1] = PaintingTile(id: 1, landscape: .mountain, state: .faceUp)
        state.purple.paintingTiles[2] = PaintingTile(id: 2, landscape: .waterfall, state: .faceUp)
        state.purple.paintingTiles[3] = PaintingTile(id: 3, landscape: .mountain, state: .faceUp)

        state.phase = .awaitingDestination(actingPlayer: .purple, die: CharacterDie(character: .artist, value: 2, isUsed: true), isHotSpringRepeat: false)
        state = try GameReducer.apply(.moveArtist(path: [0, 1, 2]), to: state)

        let maxGifts = MovementCalculator.maxArtistGiftCount(for: .purple, visitedPath: [0, 1, 2], state: state)
        #expect(maxGifts == 3)

        state = try GameReducer.apply(.artistGift(count: 3), to: state)
        #expect(state.purple.giftedPaintingCount == 3)
        #expect(state.purple.paintingTiles[3].state == .faceUp)
        #expect(state.purple.culturePoints == 6)
    }
}
