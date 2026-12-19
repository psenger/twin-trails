import SwiftUI
import TwinTrailsEngine

public struct TopGameToolbar: View {
    @Bindable var viewModel: GameSessionViewModel
    let state: GameState

    public init(viewModel: GameSessionViewModel, state: GameState) {
        self.viewModel = viewModel
        self.state = state
    }

    public var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Text("Twin Trails")
                    .font(.system(size: 16, weight: .bold, design: .serif))
                    .foregroundStyle(TwinTrailsTheme.sumiInk)
                Text("Turn \(state.turnNumber)")
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(TwinTrailsTheme.washiBackground, in: Capsule())
                    .foregroundStyle(TwinTrailsTheme.sumiInk)
            }

            if state.endgameTriggered {
                HStack(spacing: 5) {
                    Image(systemName: "flag.checkered")
                    Text("Final Turn: \(state.endgameTriggerReason ?? "Endgame Triggered")")
                        .font(.caption.bold())
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(TwinTrailsTheme.vermilion, in: Capsule())
                .foregroundStyle(.white)
            }

            if let err = viewModel.lastErrorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(TwinTrailsTheme.vermilion)
                    .lineLimit(1)
            }

            Spacer()

            // Undo / Redo
            HStack(spacing: 4) {
                Button {
                    viewModel.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .disabled(!viewModel.canUndo)
                .help("Undo (⌘Z)")

                Button {
                    viewModel.redo()
                } label: {
                    Image(systemName: "arrow.uturn.forward")
                }
                .disabled(!viewModel.canRedo)
                .help("Redo (⇧⌘Z)")
            }
            .buttonStyle(.bordered)

            // Save / Load
            HStack(spacing: 4) {
                Button {
                    viewModel.openSaveSheet()
                } label: {
                    Image(systemName: "square.and.arrow.down")
                }
                .disabled(!viewModel.canSaveGame)
                .help("Save Game… (⌘S)")

                Button {
                    viewModel.openLoadSheet()
                } label: {
                    Image(systemName: "folder")
                }
                .help("Load Game… (⌘O)")
            }
            .buttonStyle(.bordered)

            // Live Score Breakdown Popover
            Button {
                viewModel.showingLiveScores.toggle()
            } label: {
                Label("Scores", systemImage: "chart.bar.fill")
                    .font(.caption.bold())
            }
            .buttonStyle(.bordered)
            .popover(isPresented: $viewModel.showingLiveScores) {
                LiveScorePopover(state: state)
            }

            // Move Log Toggle
            Button {
                viewModel.showingMoveLog.toggle()
            } label: {
                Label("Log", systemImage: "list.bullet.rectangle")
                    .font(.caption.bold())
            }
            .buttonStyle(.bordered)
            .tint(viewModel.showingMoveLog ? TwinTrailsTheme.coastalBlue : nil)

            // Sound & Ambience Silence Toggle
            Button {
                viewModel.toggleMute()
            } label: {
                Image(systemName: viewModel.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
            }
            .buttonStyle(.bordered)
            .help(viewModel.isMuted ? "Unmute Sound & Ambience" : "Silence Sound & Ambience")

            // Help
            Button {
                viewModel.showingHelp = true
            } label: {
                Label("Help", systemImage: "questionmark.circle")
                    .font(.caption.bold())
            }
            .buttonStyle(.bordered)

            // New / Setup
            Button("Setup") {
                viewModel.returnToSetup()
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(TwinTrailsTheme.cardSurface)
        .overlay(Rectangle().frame(height: 1).foregroundStyle(TwinTrailsTheme.subtleBorder), alignment: .bottom)
    }
}

public struct LiveScorePopover: View {
    let state: GameState

    public var body: some View {
        let p = state.purple.scoreBreakdown
        let g = state.green.scoreBreakdown
        VStack(alignment: .leading, spacing: 10) {
            Text("Live Victory Point Breakdown")
                .font(.headline)
                .foregroundStyle(TwinTrailsTheme.sumiInk)

            Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 6) {
                GridRow {
                    Text("Category").font(.caption.bold()).gridColumnAlignment(.leading)
                    Text(state.configuration.name(for: .purple)).font(.caption.bold()).foregroundStyle(TwinTrailsTheme.purplePrimary)
                    Text(state.configuration.name(for: .green)).font(.caption.bold()).foregroundStyle(TwinTrailsTheme.greenPrimary)
                }
                Divider()
                GridRow {
                    Text("Faith (Temple × Garden)").font(.caption).gridColumnAlignment(.leading)
                    Text("\(state.purple.templeTrack)×\(state.purple.gardenTrack) = \(p.faith)").font(.caption)
                    Text("\(state.green.templeTrack)×\(state.green.gardenTrack) = \(g.faith)").font(.caption)
                }
                GridRow {
                    Text("Commerce (Gold Slabs)").font(.caption).gridColumnAlignment(.leading)
                    Text("\(p.commerce)").font(.caption)
                    Text("\(g.commerce)").font(.caption)
                }
                GridRow {
                    Text("Culture (Gifted Paintings)").font(.caption).gridColumnAlignment(.leading)
                    Text("\(p.culture)").font(.caption)
                    Text("\(g.culture)").font(.caption)
                }
                Divider()
                GridRow {
                    Text("Total VP").font(.subheadline.bold()).gridColumnAlignment(.leading)
                    Text("\(p.total)").font(.subheadline.bold()).foregroundStyle(TwinTrailsTheme.purplePrimary)
                    Text("\(g.total)").font(.subheadline.bold()).foregroundStyle(TwinTrailsTheme.greenPrimary)
                }
                GridRow {
                    Text("Tiebreaker Coins (0 VP)").font(.caption2).foregroundStyle(TwinTrailsTheme.mutedInk).gridColumnAlignment(.leading)
                    Text("\(p.coins)").font(.caption2).foregroundStyle(TwinTrailsTheme.mutedInk)
                    Text("\(g.coins)").font(.caption2).foregroundStyle(TwinTrailsTheme.mutedInk)
                }
            }
        }
        .padding(16)
        .frame(minWidth: 320)
    }
}

public struct MoveLogDrawer: View {
    let entries: [MoveLogEntry]
    let config: MatchConfiguration

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Move History", systemImage: "scroll.fill")
                    .font(.headline)
                    .foregroundStyle(TwinTrailsTheme.sumiInk)
                Spacer()
                Text("\(entries.count)")
                    .font(.caption.bold())
                    .foregroundStyle(TwinTrailsTheme.mutedInk)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)

            Divider()

            if entries.isEmpty {
                Text("No actions recorded yet.")
                    .font(.caption)
                    .foregroundStyle(TwinTrailsTheme.mutedInk)
                    .padding(12)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(entries.reversed()) { entry in
                            HStack(alignment: .top, spacing: 8) {
                                Circle()
                                    .fill(TwinTrailsTheme.primaryColor(for: entry.actor))
                                    .frame(width: 8, height: 8)
                                    .padding(.top, 4)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("T\(entry.turn) · \(config.name(for: entry.actor))")
                                        .font(.caption2.bold())
                                        .foregroundStyle(TwinTrailsTheme.primaryColor(for: entry.actor))
                                    Text(entry.summary)
                                        .font(.caption)
                                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                        }
                    }
                    .padding(.bottom, 10)
                }
            }
        }
        .frame(width: 245)
        .background(TwinTrailsTheme.cardSurface)
        .overlay(Rectangle().frame(width: 1).foregroundStyle(TwinTrailsTheme.subtleBorder), alignment: .leading)
    }
}

public struct EndgameSummaryView: View {
    let summary: FinalScoreSummary
    let state: GameState
    let onNewMatch: () -> Void
    let onReturnToSetup: () -> Void

    public var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()

            VStack(spacing: 18) {
                VStack(spacing: 6) {
                    if let winner = summary.winner {
                        SVGAssetView(SVGAssetName.playerAvatar(for: winner, avatar: state.configuration.avatar(for: winner)))
                            .frame(width: 64, height: 64)
                        Text("\(state.configuration.name(for: winner)) Wins!")
                            .font(.system(size: 30, weight: .bold, design: .serif))
                            .foregroundStyle(TwinTrailsTheme.primaryColor(for: winner))
                        if summary.decidedByTiebreaker {
                            Text("Decided by leftover coin tiebreaker")
                                .font(.subheadline)
                                .foregroundStyle(TwinTrailsTheme.vermilion)
                        }
                    } else {
                        SVGAssetView(.iconCompass).frame(width: 54, height: 54)
                        Text("Shared Victory!")
                            .font(.system(size: 30, weight: .bold, design: .serif))
                            .foregroundStyle(TwinTrailsTheme.sumiInk)
                        Text("Both travelers tied in Victory Points and leftover coins.")
                            .font(.subheadline)
                            .foregroundStyle(TwinTrailsTheme.mutedInk)
                    }
                    if let reason = state.endgameTriggerReason {
                        Text("Journey completed after: \(reason)")
                            .font(.caption)
                            .foregroundStyle(TwinTrailsTheme.mutedInk)
                    }
                }

                LiveScorePopover(state: state)
                    .background(TwinTrailsTheme.washiBackground, in: RoundedRectangle(cornerRadius: 12))

                HStack(spacing: 14) {
                    Button("Back to Setup", action: onReturnToSetup)
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    Button("Play Again", action: onNewMatch)
                        .buttonStyle(.borderedProminent)
                        .tint(TwinTrailsTheme.purplePrimary)
                        .controlSize(.large)
                }
            }
            .padding(28)
            .background(TwinTrailsTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(TwinTrailsTheme.gold, lineWidth: 2))
            .shadow(radius: 20)
            .frame(maxWidth: 480)
        }
    }
}
