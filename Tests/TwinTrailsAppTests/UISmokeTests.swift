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
        s.purple.goldSlabs = 2
        s.purple.paintingTiles[0].state = .gifted
        s.purple.paintingTiles[1].state = .faceUp
        s.purple.paintingTiles[2].state = .faceUp
        s.purple.paintingTiles[3].state = .faceUp
        s.green.wares = [.fan, .doll]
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
}
