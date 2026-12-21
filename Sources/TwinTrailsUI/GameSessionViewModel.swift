import Foundation
import Observation
import SwiftUI
import TwinTrailsEngine
import TwinTrailsAI

public struct HandoffPrompt: Equatable, Sendable {
    public let nextPlayer: PlayerColor
    public let title: String
    public let subtitle: String
}

public struct DiceRollAnimation: Equatable, Sendable {
    public let id: UUID
    public let startTime: Date
    public let duration: TimeInterval
    public let throwOffsets: [Double]
    public let spinDirections: [Double]
    public let phaseOffsets: [Double]

    public init(id: UUID = UUID(), startTime: Date = Date(), duration: TimeInterval = 0.88) {
        self.id = id
        self.startTime = startTime
        self.duration = duration
        self.throwOffsets = [-22, 6, 24]
        self.spinDirections = [1.0, -1.0, 1.0]
        self.phaseOffsets = [0.0, 0.06, 0.12]
    }
}

public struct MeepleHopAnimation: Equatable, Sendable {
    public let id: UUID
    public let color: PlayerColor
    public let character: CharacterType
    public let waypoints: [BoardPoint]
    /// One quadratic Bezier control point per segment (`waypoints.count - 1`).
    public let controlPoints: [BoardPoint]
    public let startTime: Date
    public let totalDuration: TimeInterval

    public init(
        id: UUID = UUID(),
        color: PlayerColor,
        character: CharacterType,
        waypoints: [BoardPoint],
        controlPoints: [BoardPoint],
        startTime: Date = Date(),
        totalDuration: TimeInterval? = nil
    ) {
        self.id = id
        self.color = color
        self.character = character
        self.waypoints = waypoints
        self.controlPoints = controlPoints
        self.startTime = startTime
        let steps = max(1, waypoints.count - 1)
        // Leisurely, unhurried human tabletop pick-up, carry, drop & wooden wobble (~2.0s for 1 step, ~2.55s for 2, ~3.1s for 3)
        self.totalDuration = totalDuration ?? (1.45 + Double(min(steps, 4)) * 0.55)
    }
}

@MainActor
@Observable
public final class GameSessionViewModel {
    public var history: MatchHistory?
    public var configuration: MatchConfiguration = MatchConfiguration()

    public var handoffPrompt: HandoffPrompt?
    public var showingHelp: Bool = false
    public var showingSaveSheet: Bool = false
    public var showingLoadSheet: Bool = false
    public var showingMoveLog: Bool = false
    public var showingLiveScores: Bool = false
    public var showingAudioPopover: Bool = false
    public var activeDiceRoll: DiceRollAnimation?
    public var activeMeepleAnimation: MeepleHopAnimation?
    public var lastErrorMessage: String?
    public var setAsideSaveURL: URL?
    public var isAIThinking: Bool = false

    /// Configurable pacing delay before each AI action (kept readable for humans; configurable for fast tests).
    public var aiActionDelay: Duration
    /// Whether AI waits for dice/meeple animations to settle before taking the next step.
    public var waitForAnimationsBeforeAIAction: Bool

    private var aiTask: Task<Void, Never>?
    private var aiControllers: [PlayerColor: HRLPlayerController] = [:]

    public var isRollingAnimation: Bool {
        activeDiceRoll != nil
    }
    public var hasSavedMatch: Bool = false

    /// Returns true when the current acting player is AI-controlled.
    public var isCurrentActorAI: Bool {
        guard let state, let actor = state.currentActor else { return false }
        return state.configuration.controller(for: actor) == .ai
    }

    /// Returns the active AI's difficulty level when the current actor is AI-controlled.
    public var activeAIDifficulty: AIDifficulty? {
        guard let state, let actor = state.currentActor,
              state.configuration.controller(for: actor) == .ai else {
            return nil
        }
        return state.configuration.aiDifficulty(for: actor)
    }

    // Hover path preview on board
    public var hoveredCoastalPath: [Int] = []
    public var hoveredMerchantPath: [MerchantNodeID] = []
    public var hoveredArtistPath: [Int] = []

    public let saveStore: SaveStore
    public let saveSlots: any SaveSlots
    public let soundEngine: SoundPlaying

    public var isSoundEffectsEnabled: Bool {
        didSet {
            soundEngine.isSoundEffectsEnabled = isSoundEffectsEnabled
        }
    }

    public var isAmbienceEnabled: Bool {
        didSet {
            soundEngine.isAmbienceEnabled = isAmbienceEnabled
        }
    }

    public var isAllAudioMuted: Bool {
        !isSoundEffectsEnabled && !isAmbienceEnabled
    }

    public var audioSymbolName: String {
        switch (isSoundEffectsEnabled, isAmbienceEnabled) {
        case (true, true):
            return "speaker.wave.2.fill"
        case (true, false), (false, true):
            return "speaker.wave.1.fill"
        case (false, false):
            return "speaker.slash.fill"
        }
    }

    public var audioStatusText: String {
        switch (isSoundEffectsEnabled, isAmbienceEnabled) {
        case (true, true):
            return "Playing ambient loop & effects"
        case (true, false):
            return "Sound effects only"
        case (false, true):
            return "Ambient loop only"
        case (false, false):
            return "All audio silenced"
        }
    }

    public init(
        saveStore: SaveStore = SaveStore(),
        saveSlots: (any SaveSlots)? = nil,
        soundEngine: SoundPlaying? = nil,
        aiActionDelay: Duration = .milliseconds(450),
        waitForAnimationsBeforeAIAction: Bool = true
    ) {
        self.saveStore = saveStore
        self.saveSlots = saveSlots ?? FileSaveSlots(directory: saveStore.savesDirectory)
        let engine = soundEngine ?? SynthesizedSoundEngine()
        self.soundEngine = engine
        self.isSoundEffectsEnabled = engine.isSoundEffectsEnabled
        self.isAmbienceEnabled = engine.isAmbienceEnabled
        self.hasSavedMatch = saveStore.hasAutosave
        self.aiActionDelay = aiActionDelay
        self.waitForAnimationsBeforeAIAction = waitForAnimationsBeforeAIAction
    }

    public var state: GameState? {
        history?.current
    }

    public var canUndo: Bool {
        history?.canUndo ?? false
    }

    public var canRedo: Bool {
        history?.canRedo ?? false
    }

    public func startNewMatch(configuration: MatchConfiguration? = nil) {
        cancelAITask()
        if let configuration {
            self.configuration = configuration
        }
        let initial = GameState.newMatch(configuration: self.configuration)
        self.history = MatchHistory(initialState: initial)
        self.handoffPrompt = nil
        self.activeDiceRoll = nil
        self.activeMeepleAnimation = nil
        self.lastErrorMessage = nil
        clearHoverPaths()
        rebuildAIControllers(for: self.configuration)
        persistAutosave()
        scheduleAITurnIfNeeded()
    }

    public func returnToSetup() {
        cancelAITask()
        persistAutosave()
        self.history = nil
        self.handoffPrompt = nil
        self.activeDiceRoll = nil
        self.activeMeepleAnimation = nil
        clearHoverPaths()
    }

    public var canSaveGame: Bool {
        guard let state else { return false }
        if case .gameOver = state.phase { return false }
        return true
    }

    public var suggestedSaveName: String {
        "Turn \(state?.turnNumber ?? 1)"
    }

    public func savedGames() -> [SavedGameSummary] {
        saveSlots.list()
    }

    @discardableResult
    public func saveGame(named name: String, replacing targetID: UUID? = nil) throws -> SavedGameSummary {
        guard let history, canSaveGame else { throw SaveSlotError.noGame }
        return try saveSlots.write(name: name, history: history, replacing: targetID)
    }

    public func deleteSavedGame(id: UUID) throws {
        try saveSlots.remove(id: id)
    }

    public func loadGame(id: UUID) throws {
        cancelAITask()
        let saved = try saveSlots.load(id: id)
        self.history = saved.history
        self.configuration = saved.history.current.configuration
        self.handoffPrompt = nil
        self.activeDiceRoll = nil
        self.activeMeepleAnimation = nil
        self.lastErrorMessage = nil
        clearHoverPaths()
        rebuildAIControllers(for: self.configuration)
        persistAutosave()
        scheduleAITurnIfNeeded()
    }

    public func openSaveSheet() {
        guard canSaveGame else { return }
        showingLoadSheet = false
        showingSaveSheet = true
    }

    public func openLoadSheet() {
        showingSaveSheet = false
        showingLoadSheet = true
    }

    @discardableResult
    public func resumeAutosaveIfAvailable() -> Bool {
        if saveStore.resumeWasInterrupted {
            setAsideSaveURL = saveStore.setAsideCrashedAutosave()
            hasSavedMatch = saveStore.hasAutosave
            return false
        }
        guard saveStore.hasAutosave else { return false }
        do {
            cancelAITask()
            try saveStore.markResuming()
            let loaded = try saveStore.loadAutosave()
            self.history = loaded
            self.configuration = loaded.current.configuration
            self.handoffPrompt = nil
            self.activeDiceRoll = nil
            self.activeMeepleAnimation = nil
            self.lastErrorMessage = nil
            clearHoverPaths()
            rebuildAIControllers(for: self.configuration)
            saveStore.resumeSucceeded()
            scheduleAITurnIfNeeded()
            return true
        } catch {
            saveStore.resumeSucceeded()
            self.lastErrorMessage = "Could not load saved match: \(error.localizedDescription)"
            return false
        }
    }

    public func resumeSavedMatch() {
        _ = resumeAutosaveIfAvailable()
    }

    public func perform(_ action: GameAction) {
        guard var currentHistory = history else { return }
        let before = currentHistory.current
        let previousActor = before.currentActor

        do {
            let hopAnimation = makeMeepleHopAnimation(for: action, before: before)
            let after = try currentHistory.apply(action)
            self.history = currentHistory
            self.lastErrorMessage = nil
            clearHoverPaths()

            if let hopAnimation {
                triggerMeepleHopAnimation(hopAnimation)
            }

            playSound(for: action, before: before, after: after)

            if case .rollDice = action {
                triggerDiceRollAnimation()
            }

            // Show Pass-the-Mac handoff cue ONLY when both players are Human and the acting player changes.
            if after.configuration.isBothHuman,
               let nextActor = after.currentActor,
               let prev = previousActor,
               nextActor != prev {
                self.handoffPrompt = makeHandoffPrompt(for: after, nextActor: nextActor)
            } else {
                self.handoffPrompt = nil
            }

            if case .gameOver = after.phase {
                cancelAITask()
                saveStore.clearAutosave()
                hasSavedMatch = false
            } else {
                persistAutosave()
                scheduleAITurnIfNeeded()
            }
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func dismissHandoff() {
        handoffPrompt = nil
    }

    public func undo() {
        cancelAITask()
        guard var currentHistory = history, currentHistory.canUndo else { return }
        _ = currentHistory.undo()

        // In a Human vs AI match, rewind past any intermediate AI steps back to the Human's previous decision.
        let config = currentHistory.current.configuration
        let hasHuman = config.purpleController == .human || config.greenController == .human
        let hasAI = config.purpleController == .ai || config.greenController == .ai
        if hasHuman && hasAI {
            while currentHistory.canUndo,
                  let actor = currentHistory.current.currentActor,
                  config.controller(for: actor) == .ai {
                _ = currentHistory.undo()
            }
        }

        self.history = currentHistory
        self.handoffPrompt = nil
        self.activeDiceRoll = nil
        self.activeMeepleAnimation = nil
        self.lastErrorMessage = nil
        clearHoverPaths()
        persistAutosave()

        // Only re-schedule AI if undo landed on an AI state (e.g., Turn 1 before human's first turn or AI vs AI).
        if let actor = currentHistory.current.currentActor,
           currentHistory.current.configuration.controller(for: actor) == .ai {
            scheduleAITurnIfNeeded()
        }
    }

    public func redo() {
        cancelAITask()
        guard var currentHistory = history, currentHistory.canRedo else { return }
        _ = currentHistory.redo()
        self.history = currentHistory
        self.handoffPrompt = nil
        self.activeDiceRoll = nil
        self.activeMeepleAnimation = nil
        self.lastErrorMessage = nil
        clearHoverPaths()
        persistAutosave()
        scheduleAITurnIfNeeded()
    }

    public func cancelAITask() {
        aiTask?.cancel()
        aiTask = nil
        isAIThinking = false
    }

    private func rebuildAIControllers(for config: MatchConfiguration) {
        aiControllers.removeAll()
        let baseSeed = config.seed ?? UInt64.random(in: 1...UInt64.max)
        if config.purpleController == .ai {
            aiControllers[.purple] = HRLPlayerController.bundled(
                difficulty: config.purpleAIDifficulty,
                seed: baseSeed &* 6364136223846793005 &+ 17
            )
        }
        if config.greenController == .ai {
            aiControllers[.green] = HRLPlayerController.bundled(
                difficulty: config.greenAIDifficulty,
                seed: baseSeed &* 6364136223846793005 &+ 31
            )
        }
    }

    private func scheduleAITurnIfNeeded() {
        cancelAITask()
        guard let currentState = state,
              let actor = currentState.currentActor,
              currentState.configuration.controller(for: actor) == .ai else {
            return
        }
        if case .gameOver = currentState.phase {
            return
        }

        let controller: HRLPlayerController
        if let existing = aiControllers[actor] {
            controller = existing
        } else {
            let fresh = HRLPlayerController.bundled(difficulty: currentState.configuration.aiDifficulty(for: actor))
            aiControllers[actor] = fresh
            controller = fresh
        }

        isAIThinking = true
        let delay = aiActionDelay
        let shouldWaitForAnimations = waitForAnimationsBeforeAIAction

        aiTask = Task { @MainActor [weak self] in
            guard let self else { return }

            // Let active dice roll or meeple hop animations play out before the AI takes the next action.
            if shouldWaitForAnimations {
                while !Task.isCancelled && (self.activeDiceRoll != nil || self.activeMeepleAnimation != nil) {
                    try? await Task.sleep(for: .milliseconds(40))
                }
            }

            if delay > .zero {
                try? await Task.sleep(for: delay)
            }

            guard !Task.isCancelled else {
                self.isAIThinking = false
                return
            }

            guard let latestState = self.state,
                  let latestActor = latestState.currentActor,
                  latestActor == actor,
                  latestState.configuration.controller(for: latestActor) == .ai else {
                self.isAIThinking = false
                return
            }

            let legal = LegalActionGenerator.legalActions(in: latestState)
            guard !legal.isEmpty else {
                self.isAIThinking = false
                return
            }

            let chosen = await Task.detached(priority: .userInitiated) {
                controller.chooseActionSync(in: latestState, legalActions: legal)
            }.value

            guard !Task.isCancelled else {
                self.isAIThinking = false
                return
            }

            // Verify state did not change (e.g., via Undo or Return to Setup) while computing.
            guard self.state == latestState else {
                self.isAIThinking = false
                return
            }

            self.isAIThinking = false
            self.perform(chosen)
        }
    }

    public func setAllAudioEnabled(_ enabled: Bool) {
        isSoundEffectsEnabled = enabled
        isAmbienceEnabled = enabled
    }

    public func clearHoverPaths() {
        hoveredCoastalPath = []
        hoveredMerchantPath = []
        hoveredArtistPath = []
    }

    private func persistAutosave() {
        guard let history else { return }
        try? saveStore.saveAutosave(history)
        hasSavedMatch = saveStore.hasAutosave
    }

    private func triggerDiceRollAnimation() {
        let roll = DiceRollAnimation()
        activeDiceRoll = roll
        let rollID = roll.id
        let waitMs = Int((roll.duration + 0.06) * 1000)

        // Subtle secondary wooden clatter taps as dice bounce & settle
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(210))
            if self?.activeDiceRoll?.id == rollID {
                self?.soundEngine.play(.meepleMove)
            }
            try? await Task.sleep(for: .milliseconds(240))
            if self?.activeDiceRoll?.id == rollID {
                self?.soundEngine.play(.meepleMove)
            }
        }

        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(waitMs))
            if self?.activeDiceRoll?.id == rollID {
                self?.activeDiceRoll = nil
            }
        }
    }

    private func triggerMeepleHopAnimation(_ animation: MeepleHopAnimation) {
        activeMeepleAnimation = animation
        let animID = animation.id
        let dropSoundMs = Int(animation.totalDuration * 0.84 * 1000)
        let waitMs = Int((animation.totalDuration + 0.06) * 1000)

        // Play the crisp wooden set-down tap right as the piece lands
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(dropSoundMs))
            if self?.activeMeepleAnimation?.id == animID {
                self?.soundEngine.play(.meepleMove)
            }
        }

        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(waitMs))
            if self?.activeMeepleAnimation?.id == animID {
                self?.activeMeepleAnimation = nil
            }
        }
    }

    private func makeMeepleHopAnimation(for action: GameAction, before: GameState) -> MeepleHopAnimation? {
        guard case .awaitingDestination(let actor, let die, _) = before.phase else { return nil }
        switch action {
        case .movePilgrim:
            let move = MovementCalculator.pilgrimMove(for: actor, dieValue: die.value, in: before)
            let pts = move.path.map { before.topology.coastalNode($0).position }
            guard pts.count >= 2 else { return nil }
            let ctrls = (0..<(move.path.count - 1)).map { idx in
                BoardCurves.coastalControlPoint(from: move.path[idx])
            }
            return MeepleHopAnimation(color: actor, character: .pilgrim, waypoints: pts, controlPoints: ctrls)

        case .moveMerchant(let path):
            let pts = path.map { before.topology.position(of: $0) }
            guard pts.count >= 2 else { return nil }
            let ctrls = (0..<(path.count - 1)).map { idx in
                BoardCurves.orangeRoadControlPoint(from: path[idx], to: path[idx + 1], topology: before.topology)
            }
            return MeepleHopAnimation(color: actor, character: .merchant, waypoints: pts, controlPoints: ctrls)

        case .moveArtist(let path):
            let pts = path.map { before.topology.region($0).center }
            guard pts.count >= 2 else { return nil }
            let ctrls = (0..<(pts.count - 1)).map { idx in
                BoardCurves.artistArcControlPoint(from: pts[idx], to: pts[idx + 1])
            }
            return MeepleHopAnimation(color: actor, character: .artist, waypoints: pts, controlPoints: ctrls)

        default:
            return nil
        }
    }

    private func playSound(for action: GameAction, before: GameState, after: GameState) {
        let purpleSlabsGained = max(0, after.purple.goldSlabs - before.purple.goldSlabs)
        let greenSlabsGained = max(0, after.green.goldSlabs - before.green.goldSlabs)
        let totalSlabsGained = purpleSlabsGained + greenSlabsGained

        let purpleWealthDelta = (after.purple.goldSlabs * BoardTopology.coinsPerGoldSlab + after.purple.coins)
            - (before.purple.goldSlabs * BoardTopology.coinsPerGoldSlab + before.purple.coins)
        let greenWealthDelta = (after.green.goldSlabs * BoardTopology.coinsPerGoldSlab + after.green.coins)
            - (before.green.goldSlabs * BoardTopology.coinsPerGoldSlab + before.green.coins)
        let coinsEarned = max(0, purpleWealthDelta) + max(0, greenWealthDelta)

        if case .gameOver = after.phase {
            if totalSlabsGained > 0 {
                soundEngine.play(.goldSlab)
                soundEngine.play(.endgame, after: 0.28)
            } else {
                soundEngine.play(.endgame)
            }
            return
        }

        if totalSlabsGained > 0 {
            // Coins clink into the tray first, then each forged gold bar clangs into its slot.
            if coinsEarned > 0 {
                soundEngine.play(.coinGain)
            }
            let baseDelay = coinsEarned > 0 ? 0.16 : 0.0
            for idx in 0..<totalSlabsGained {
                soundEngine.play(.goldSlab, after: baseDelay + Double(idx) * 0.20)
            }
            return
        }

        switch action {
        case .rollDice:
            soundEngine.play(.diceRoll)
        case .movePilgrim, .moveMerchant, .moveArtist:
            // Landing tap is timed with the piece set-down in triggerMeepleHopAnimation
            break
        case .sellWares, .resolvePilgrimSpace:
            soundEngine.play(coinsEarned > 0 ? .coinGain : .meepleMove)
        case .artistPaint, .artistGift:
            soundEngine.play(.tileFlip)
        case .claimOrStealWaveTile, .spendHotSpring:
            soundEngine.play(.waveClaim)
        default:
            break
        }
    }

    private func makeHandoffPrompt(for state: GameState, nextActor: PlayerColor) -> HandoffPrompt {
        let name = state.configuration.name(for: nextActor)
        switch state.phase {
        case .awaitingRoll:
            return HandoffPrompt(
                nextPlayer: nextActor,
                title: "Pass to \(name)",
                subtitle: "Turn \(state.turnNumber) — Roll all 3 character dice."
            )
        case .awaitingDieSelection(_, let pickIndex):
            let pickLabel = pickIndex == 0 ? "1st Pick" : (pickIndex == 1 ? "2nd Pick" : "3rd Pick")
            return HandoffPrompt(
                nextPlayer: nextActor,
                title: "Pass to \(name)",
                subtitle: "\(pickLabel) — Draft an available character die."
            )
        case .awaitingSpaceAction(_, .robustMerchantOverflowDiscard, _, _):
            return HandoffPrompt(
                nextPlayer: nextActor,
                title: "Pass to \(name)",
                subtitle: "Robust Merchant was stolen! Choose 1 Ware to return to the bag."
            )
        default:
            return HandoffPrompt(
                nextPlayer: nextActor,
                title: "Pass to \(name)",
                subtitle: "Your turn to act."
            )
        }
    }
}
