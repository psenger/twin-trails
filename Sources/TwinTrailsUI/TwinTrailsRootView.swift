import SwiftUI
import TwinTrailsEngine

public struct TwinTrailsRootView: View {
    @State private var viewModel: GameSessionViewModel

    public init(viewModel: GameSessionViewModel? = nil) {
        self._viewModel = State(initialValue: viewModel ?? GameSessionViewModel())
    }

    public var body: some View {
        Group {
            if let state = viewModel.state {
                activeMatchView(state: state)
            } else {
                SetupView(viewModel: viewModel)
            }
        }
        .sheet(isPresented: $viewModel.showingHelp) {
            HelpView()
        }
        .sheet(isPresented: $viewModel.showingSaveSheet) {
            SaveGameSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showingLoadSheet) {
            LoadGameSheet(viewModel: viewModel)
        }
        .task {
            if viewModel.state == nil {
                _ = viewModel.resumeAutosaveIfAvailable()
            }
        }
        .focusedSceneValue(\.twinTrailsSession, viewModel)
        .preferredColorScheme(.light)
    }

    private func activeMatchView(state: GameState) -> some View {
        ZStack {
            VStack(spacing: 0) {
                TopGameToolbar(viewModel: viewModel, state: state)

                HStack(spacing: 0) {
                    // Left: Expanded Purple Player Character Mats
                    PlayerMatsPanel(state: state, color: .purple)
                        .frame(width: 340)
                        .overlay(Rectangle().frame(width: 1).foregroundStyle(TwinTrailsTheme.subtleBorder), alignment: .trailing)

                    // Center: Proportional 1200x760 Island Board + Bottom Dice & Action Tray
                    VStack(spacing: 0) {
                        IslandBoardView(viewModel: viewModel, state: state)
                            .padding(8)
                            .background(CenterStageBackdropView())
                            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)

                        DiceDraftAndActionView(viewModel: viewModel, state: state)
                            .frame(minWidth: 0, maxWidth: .infinity)
                    }
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .layoutPriority(1)

                    // Right: Expanded Green Player Character Mats
                    PlayerMatsPanel(state: state, color: .green)
                        .frame(width: 340)
                        .overlay(Rectangle().frame(width: 1).foregroundStyle(TwinTrailsTheme.subtleBorder), alignment: .leading)
                }
                .overlay(alignment: .trailing) {
                    // Collapsible Move History Drawer overlays cleanly so it never squeezes the board
                    if viewModel.showingMoveLog {
                        MoveLogDrawer(entries: state.moveLog, config: state.configuration)
                            .shadow(color: Color.black.opacity(0.14), radius: 10, x: -4)
                            .transition(.move(edge: .trailing))
                    }
                }
                .clipped()
            }

            if case .gameOver(let summary) = state.phase {
                EndgameSummaryView(
                    summary: summary,
                    state: state,
                    onNewMatch: {
                        viewModel.startNewMatch()
                    },
                    onReturnToSetup: {
                        viewModel.returnToSetup()
                    }
                )
            }
        }
    }
}

private struct TwinTrailsSessionKey: FocusedValueKey {
    typealias Value = GameSessionViewModel
}

public extension FocusedValues {
    var twinTrailsSession: GameSessionViewModel? {
        get { self[TwinTrailsSessionKey.self] }
        set { self[TwinTrailsSessionKey.self] = newValue }
    }
}
