import Foundation
import Testing
import TwinTrailsEngine
@testable import TwinTrailsUI

@Suite("Session ViewModel & SaveStore Tests")
struct SessionAndPersistenceUITests {
    @Test @MainActor func saveStoreRoundTripsAndViewModelHandlesUndoRedoAndHandoff() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TwinTrailsTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = SaveStore(directory: tempDir)
        let sound = NoOpSoundEngine()
        let vm = GameSessionViewModel(saveStore: store, soundEngine: sound)

        #expect(!vm.hasSavedMatch)
        vm.startNewMatch(configuration: MatchConfiguration(purpleName: "Aiko", greenName: "Kenji", compassPlayer: .purple, waveTileMode: .random, seed: 4242))
        #expect(vm.hasSavedMatch)
        #expect(!vm.canUndo)

        // Roll dice -> plays dice sound and enables undo
        vm.perform(.rollDice)
        #expect(vm.canUndo)
        #expect(sound.playedEffects.contains(.diceRoll))

        // Select Pilgrim, move, skip -> actor switches to Green -> handoff prompt appears!
        vm.perform(.selectDie(.pilgrim))
        if let move = vm.state.flatMap({ LegalActionGenerator.legalActions(in: $0).first }) {
            vm.perform(move)
        }
        if case .awaitingSpaceAction = vm.state?.phase {
            vm.perform(.skipSpaceAction)
        }
        #expect(vm.state?.currentActor == .green)
        #expect(vm.handoffPrompt?.nextPlayer == .green)

        // Verify Undo & Redo
        let beforeUndo = vm.state
        vm.undo()
        #expect(vm.state != beforeUndo)
        #expect(vm.canRedo)
        vm.redo()
        #expect(vm.state == beforeUndo)

        // Verify resuming in a fresh ViewModel restores exact state from disk
        let vm2 = GameSessionViewModel(saveStore: store, soundEngine: NoOpSoundEngine())
        #expect(vm2.hasSavedMatch)
        #expect(vm2.resumeAutosaveIfAvailable())
        #expect(vm2.history == vm.history)
    }

    @Test @MainActor func namedSaveSlotsEnforceLimitOrderingReplaceDeleteAndLoad() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TwinTrailsSavesTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = SaveStore(directory: tempDir)
        let slots = FileSaveSlots(directory: store.savesDirectory)
        let vm = GameSessionViewModel(saveStore: store, saveSlots: slots, soundEngine: NoOpSoundEngine())

        // No game active yet -> cannot save
        #expect(!vm.canSaveGame)
        #expect(throws: SaveSlotError.noGame) {
            try vm.saveGame(named: "Early")
        }

        vm.startNewMatch(configuration: MatchConfiguration(purpleName: "Sora", greenName: "Ren", seed: 101))
        #expect(vm.canSaveGame)
        #expect(vm.suggestedSaveName == "Turn 1")

        // Blank name rejected
        #expect(throws: SaveSlotError.blankName) {
            try vm.saveGame(named: "   \n  ")
        }

        // Long names trimmed and clipped to 30 chars
        let longName = "  " + String(repeating: "A", count: 45) + "  "
        let first = try vm.saveGame(named: longName)
        #expect(first.name.count == SaveLimit.maxNameLength)

        // Save 4 more slots (reaching max 5) — autosave does NOT count toward the 5-slot cap
        vm.perform(.rollDice)
        let rolledHistory = vm.history
        var ids = [first.id]
        for i in 2...SaveLimit.maxSaves {
            let summary = try vm.saveGame(named: "Slot \(i)")
            ids.append(summary.id)
        }
        #expect(vm.savedGames().count == SaveLimit.maxSaves)

        // 6th new save fails with .full
        #expect(throws: SaveSlotError.full) {
            try vm.saveGame(named: "Overflow")
        }

        // Replacing an existing slot succeeds even when full
        let replaced = try vm.saveGame(named: "Replaced Slot 2", replacing: ids[1])
        #expect(replaced.id == ids[1])
        #expect(replaced.name == "Replaced Slot 2")
        #expect(vm.savedGames().count == SaveLimit.maxSaves)

        // Start a brand-new different match, then load the replaced slot and confirm exact restoration
        vm.startNewMatch(configuration: MatchConfiguration(purpleName: "Other", greenName: "Match", seed: 999))
        #expect(vm.history != rolledHistory)
        try vm.loadGame(id: replaced.id)
        #expect(vm.history == rolledHistory)

        // Deleting a slot reduces count and frees a slot
        try vm.deleteSavedGame(id: first.id)
        #expect(vm.savedGames().count == SaveLimit.maxSaves - 1)
        _ = try vm.saveGame(named: "Fresh Fifth")
        #expect(vm.savedGames().count == SaveLimit.maxSaves)
    }

    @Test @MainActor func interruptedResumeSetsAsideCrashedAutosave() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TwinTrailsCrashGuard-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = SaveStore(directory: tempDir)
        let vm = GameSessionViewModel(saveStore: store, soundEngine: NoOpSoundEngine())
        vm.startNewMatch(configuration: MatchConfiguration(seed: 77))
        #expect(store.hasAutosave)

        // Simulate a crash while resuming (marker left behind)
        try store.markResuming()
        let vmAfterCrash = GameSessionViewModel(saveStore: store, soundEngine: NoOpSoundEngine())
        let resumed = vmAfterCrash.resumeAutosaveIfAvailable()
        #expect(!resumed)
        #expect(vmAfterCrash.setAsideSaveURL != nil)
        #expect(!store.hasAutosave)
        #expect(!store.resumeWasInterrupted)
    }

    @Test @MainActor func synthesizedSoundBuffersGenerateCleanlyAcrossVariations() {
        let engine = SynthesizedSoundEngine(enableHardware: false)
        let effects: [SoundEffect] = [.diceRoll, .meepleMove, .coinGain, .goldSlab, .tileFlip, .waveClaim, .endgame]
        let variations = [0, 1, 2, 7, 17, 50, Int.max, Int.min, -1]

        for effect in effects {
            for variation in variations {
                let buffer = engine.makeBuffer(for: effect, variation: variation)
                #expect(buffer != nil, "Expected non-nil PCM buffer for \(effect) variation \(variation)")
                if let buffer {
                    #expect(buffer.frameLength > 0)
                }
            }
        }

        // Verify the bundled seamless island ambience loop exists in TwinTrailsUI resources
        let ambienceURL = SynthesizedSoundEngine.ambienceResourceURL()
        #expect(ambienceURL != nil, "Expected bundled island-ambience-loop.m4a in Audio resources")
        if let ambienceURL {
            #expect(FileManager.default.fileExists(atPath: ambienceURL.path))
        }
    }

    @Test @MainActor func setupViewDefaultsToHumanVsHumanAndCreatesAIConfigurations() {
        let defaultConfig = SetupView.makeConfiguration()
        #expect(defaultConfig.purpleController == .human)
        #expect(defaultConfig.greenController == .human)
        #expect(defaultConfig.isBothHuman)

        // Verify all 5 ordered Romanized Japanese difficulty menu titles
        let menuTitles = AIDifficulty.allCases.map(\.menuTitle)
        #expect(menuTitles == [
            "Grasshopper — Trivial",
            "Deshi — Novice",
            "Tabibito — Traveler",
            "Takumi — Artisan",
            "Sensei — Master"
        ])

        let soloConfig = SetupView.makeConfiguration(
            purpleName: "  Aiko  ",
            greenName: "Sensei Bot",
            purpleController: .human,
            greenController: .ai,
            greenAIDifficulty: .sensei,
            compassPlayer: .purple,
            waveTileMode: .manual(pilgrim: .sideB, merchant: .sideA, artist: .sideB)
        )
        #expect(soloConfig.purpleName == "Aiko")
        #expect(soloConfig.purpleController == .human)
        #expect(soloConfig.greenController == .ai)
        #expect(soloConfig.greenAIDifficulty == .sensei)
        #expect(!soloConfig.isBothHuman)
    }

    @Test @MainActor func humanVsAIAutoExecutesSuppressesHandoffAndRewindsCleanlyOnUndo() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TwinTrailsAITurnTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = SaveStore(directory: tempDir)
        let vm = GameSessionViewModel(
            saveStore: store,
            soundEngine: NoOpSoundEngine(),
            aiActionDelay: .milliseconds(5),
            waitForAnimationsBeforeAIAction: false
        )

        let config = MatchConfiguration(
            purpleName: "Aiko",
            greenName: "Sensei",
            purpleController: .human,
            greenController: .ai,
            greenAIDifficulty: .sensei,
            compassPlayer: .purple,
            waveTileMode: .random,
            seed: 2026
        )
        vm.startNewMatch(configuration: config)
        #expect(!vm.isCurrentActorAI)
        #expect(vm.handoffPrompt == nil)

        // Human plays Pick 1 (roll -> select Pilgrim -> move -> space action)
        vm.perform(.rollDice)
        vm.perform(.selectDie(.pilgrim))
        if let move = vm.state.flatMap({ LegalActionGenerator.legalActions(in: $0).first }) {
            vm.perform(move)
        }
        let stateBeforeHumanFinishesPick1 = vm.state
        if case .awaitingSpaceAction = vm.state?.phase {
            vm.perform(.skipSpaceAction)
        }

        // Control passed to Green (AI): no Pass-the-Mac handoff overlay should block the AI.
        #expect(vm.handoffPrompt == nil)
        #expect(vm.state?.currentActor == .green)
        #expect(vm.isCurrentActorAI)
        #expect(vm.activeAIDifficulty == .sensei)

        // Wait for AI to automatically complete Pick 2 and return control to Purple (Human) for Pick 3.
        for _ in 0..<200 {
            if vm.state?.currentActor == .purple && vm.state?.currentPickIndex == 2 {
                break
            }
            try await Task.sleep(for: .milliseconds(25))
        }

        #expect(vm.state?.currentActor == .purple)
        #expect(vm.state?.currentPickIndex == 2)
        #expect(!vm.isCurrentActorAI)
        // Single-human match must NOT display a Pass-the-Mac handoff prompt when returning to the human.
        #expect(vm.handoffPrompt == nil)

        // Triggering Undo must cancel any AI task and rewind past all of Green AI's steps back to Purple's prior decision.
        vm.undo()
        #expect(!vm.isAIThinking)
        #expect(vm.state?.currentActor == .purple)
        #expect(vm.state == stateBeforeHumanFinishesPick1)

        // Confirm AI does not unexpectedly mutate state while waiting for the Human to pick a different action.
        try await Task.sleep(for: .milliseconds(60))
        #expect(vm.state == stateBeforeHumanFinishesPick1)

        // Start an AI-first match and verify Return to Setup cancels AI execution cleanly.
        let aiFirstConfig = MatchConfiguration(
            purpleController: .ai,
            greenController: .ai,
            purpleAIDifficulty: .grasshopper,
            greenAIDifficulty: .deshi,
            compassPlayer: .purple,
            waveTileMode: .disabled,
            seed: 909
        )
        vm.startNewMatch(configuration: aiFirstConfig)
        #expect(vm.isCurrentActorAI)
        vm.returnToSetup()
        #expect(vm.history == nil)
        #expect(!vm.isAIThinking)
        try await Task.sleep(for: .milliseconds(60))
        #expect(vm.history == nil)
    }
}
