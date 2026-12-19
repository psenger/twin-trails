import AppKit
import SwiftUI
import Testing
import TwinTrailsEngine
@testable import TwinTrailsUI

@Test @MainActor func uiModuleCompiles() {
    let view = TwinTrailsRootView()
    _ = view
}

@Test @MainActor func renderBoardPreviewIfRequested() throws {
    guard ProcessInfo.processInfo.environment["TWIN_TRAILS_SNAPSHOT"] == "1" else { return }
    let vm = GameSessionViewModel(
        saveStore: SaveStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("snap-\(UUID().uuidString)")),
        soundEngine: NoOpSoundEngine()
    )
    vm.startNewMatch(configuration: MatchConfiguration(waveTileMode: .random, seed: 42))
    vm.perform(.rollDice)
    // Populate sample Wares & face-up Paintings so we can visually inspect their size & legibility
    if var hist = vm.history {
        var s = hist.current
        s.purple.wares = [.kimono, .pottery, .doll, .fan]
        s.purple.coins = 7
        s.purple.goldSlabs = 4
        s.purple.paintingTiles[0].state = .gifted
        s.purple.paintingTiles[1].state = .faceUp
        s.purple.paintingTiles[2].state = .faceUp
        s.purple.paintingTiles[3].state = .faceUp
        s.green.wares = [.fan, .doll]
        s.green.coins = 5
        s.green.goldSlabs = 3
        s.green.paintingTiles[0].state = .faceUp
        s.green.paintingTiles[1].state = .faceUp
        hist = MatchHistory(initialState: s)
        vm.history = hist
    }
    let root = TwinTrailsRootView(viewModel: vm)
        .frame(width: 1400, height: 880)

    let renderer = ImageRenderer(content: root)
    renderer.scale = 1.0
    if let cgImage = renderer.cgImage {
        let rep = NSBitmapImageRep(cgImage: cgImage)
        if let png = rep.representation(using: .png, properties: [:]) {
            try png.write(to: URL(fileURLWithPath: "/tmp/board-check.png"))
        }
    }

    // Also render a zoomed 2x preview of the Merchant coin pile, forged gold bars, and all 12 SVG variants
    let treasurePreview = VStack(alignment: .leading, spacing: 14) {
        Text("6 Japanese Coin Variants (Kan'ei Tsuho)").font(.headline)
        HStack(spacing: 10) {
            ForEach(0..<SVGAssetName.coinVariants.count, id: \.self) { i in
                SVGAssetView(SVGAssetName.coinVariant(for: i))
                    .frame(width: 64, height: 64)
            }
        }
        Text("6 Hand-Forged Gold Bar Variants (Tenpo Oval)").font(.headline)
        HStack(spacing: 8) {
            ForEach(0..<SVGAssetName.goldBarVariants.count, id: \.self) { i in
                SVGAssetView(SVGAssetName.goldBarVariant(for: i))
                    .frame(width: 80, height: 47)
            }
        }
        Text("Purple Merchant Mat (7 overlapping coins + 6 forged bars)").font(.headline)
        VStack(spacing: 8) {
            MerchantCoinPileView(coins: 7, goldSlabs: 6, playerColor: .purple)
            MerchantGoldBarsRow(goldSlabs: 6, playerColor: .purple)
        }
        .frame(width: 302)
        Text("Green Merchant Mat (9 overlapping coins + 3 forged bars)").font(.headline)
        VStack(spacing: 8) {
            MerchantCoinPileView(coins: 9, goldSlabs: 3, playerColor: .green)
            MerchantGoldBarsRow(goldSlabs: 3, playerColor: .green)
        }
        .frame(width: 302)
    }
    .padding(20)
    .background(TwinTrailsTheme.cardSurface)

    let treasureRenderer = ImageRenderer(content: treasurePreview)
    treasureRenderer.scale = 2.0
    if let cgImage = treasureRenderer.cgImage {
        let rep = NSBitmapImageRep(cgImage: cgImage)
        if let png = rep.representation(using: .png, properties: [:]) {
            try png.write(to: URL(fileURLWithPath: "/tmp/treasure-check.png"))
        }
    }
}
