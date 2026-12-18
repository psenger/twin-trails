import SwiftUI
import TwinTrailsEngine

public struct SetupView: View {
    @Bindable var viewModel: GameSessionViewModel

    @State private var purpleName: String = "Purple"
    @State private var greenName: String = "Green"
    @State private var compassPlayer: PlayerColor = .purple
    @State private var waveModeSelection: WaveModeTab = .random
    @State private var pilgrimSide: WaveTileSide = .sideA
    @State private var merchantSide: WaveTileSide = .sideA
    @State private var artistSide: WaveTileSide = .sideA

    private enum WaveModeTab: String, CaseIterable, Identifiable {
        case random = "Random Sides"
        case manual = "Choose Sides"
        case disabled = "Disabled"
        var id: String { rawValue }
    }

    public init(viewModel: GameSessionViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ZStack {
            CenterStageBackdropView().ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    // Header Banner
                    VStack(spacing: 10) {
                        HStack(spacing: 16) {
                            SVGAssetView(.meeplePurplePilgrim).frame(width: 48, height: 48)
                            SVGAssetView(.iconCompass).frame(width: 44, height: 44)
                            SVGAssetView(.meepleGreenArtist).frame(width: 48, height: 48)
                        }
                        Text("Twin Trails")
                            .font(.system(size: 40, weight: .bold, design: .serif))
                            .foregroundStyle(TwinTrailsTheme.sumiInk)
                        Text("A Journey for Two")
                            .font(.system(size: 18, weight: .medium, design: .serif))
                            .foregroundStyle(TwinTrailsTheme.mutedInk)
                    }
                    .padding(.top, 12)

                    if viewModel.setAsideSaveURL != nil {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(TwinTrailsTheme.vermilion)
                            Text("The last automatic save was set aside after an interrupted launch.")
                                .font(.callout)
                                .foregroundStyle(TwinTrailsTheme.sumiInk)
                            Spacer()
                        }
                        .padding(12)
                        .background(TwinTrailsTheme.cardSurface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(TwinTrailsTheme.vermilion.opacity(0.4), lineWidth: 1))
                        .frame(maxWidth: 760)
                    }

                    // Resume Saved Match Banner (if available)
                    if viewModel.hasSavedMatch {
                        HStack(spacing: 16) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.title2)
                                .foregroundStyle(TwinTrailsTheme.vermilion)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Unfinished Journey Found")
                                    .font(.headline)
                                    .foregroundStyle(TwinTrailsTheme.sumiInk)
                                Text("Continue right where both travelers left off.")
                                    .font(.subheadline)
                                    .foregroundStyle(TwinTrailsTheme.mutedInk)
                            }
                            Spacer()
                            Button("Resume Saved Match") {
                                viewModel.resumeSavedMatch()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(TwinTrailsTheme.vermilion)
                        }
                        .padding(16)
                        .background(TwinTrailsTheme.cardSurface, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(TwinTrailsTheme.vermilion.opacity(0.45), lineWidth: 1.5)
                        )
                        .frame(maxWidth: 760)
                    }

                    // Player Configuration Card
                    VStack(alignment: .leading, spacing: 16) {
                        Label("Travelers & Compass First Player", systemImage: "person.2.fill")
                            .font(.headline)
                            .foregroundStyle(TwinTrailsTheme.sumiInk)

                        HStack(spacing: 20) {
                            playerCard(
                                color: .purple,
                                name: $purpleName,
                                subtitle: "3 Moon · 3 Waterfall · 2 Mountain · 2 Bamboo"
                            )
                            playerCard(
                                color: .green,
                                name: $greenName,
                                subtitle: "2 Moon · 2 Waterfall · 3 Mountain · 3 Bamboo"
                            )
                        }
                    }
                    .padding(20)
                    .background(TwinTrailsTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(TwinTrailsTheme.subtleBorder, lineWidth: 1))
                    .frame(maxWidth: 760)

                    // Wave Tile Configuration Card
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Label("Wave Tiles Module", systemImage: "water.waves")
                                .font(.headline)
                                .foregroundStyle(TwinTrailsTheme.sumiInk)
                            Spacer()
                            Picker("Wave Mode", selection: $waveModeSelection) {
                                ForEach(WaveModeTab.allCases) { tab in
                                    Text(tab.rawValue).tag(tab)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 320)
                        }

                        switch waveModeSelection {
                        case .random:
                            Text("Each of the 3 double-sided Wave tiles will be placed on a random side at the start of the journey.")
                                .font(.subheadline)
                                .foregroundStyle(TwinTrailsTheme.mutedInk)
                        case .disabled:
                            Text("Play without Wave tiles. The 3 Wave ocean slots remain empty and Seashore spaces have no effect.")
                                .font(.subheadline)
                                .foregroundStyle(TwinTrailsTheme.mutedInk)
                        case .manual:
                            HStack(spacing: 14) {
                                wavePickerCard(kind: .pilgrim, side: $pilgrimSide)
                                wavePickerCard(kind: .merchant, side: $merchantSide)
                                wavePickerCard(kind: .artist, side: $artistSide)
                            }
                        }
                    }
                    .padding(20)
                    .background(TwinTrailsTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(TwinTrailsTheme.subtleBorder, lineWidth: 1))
                    .frame(maxWidth: 760)

                    // Primary Actions
                    HStack(spacing: 14) {
                        Button {
                            viewModel.showingHelp = true
                        } label: {
                            Label("Rules & Help", systemImage: "book.fill")
                                .frame(minWidth: 130)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)

                        Button {
                            viewModel.openLoadSheet()
                        } label: {
                            Label("Load Game…", systemImage: "folder")
                                .frame(minWidth: 130)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)

                        Button {
                            let mode: WaveTileMode
                            switch waveModeSelection {
                            case .random: mode = .random
                            case .disabled: mode = .disabled
                            case .manual: mode = .manual(pilgrim: pilgrimSide, merchant: merchantSide, artist: artistSide)
                            }
                            let config = MatchConfiguration(
                                purpleName: purpleName.trimmingCharacters(in: .whitespacesAndNewlines),
                                greenName: greenName.trimmingCharacters(in: .whitespacesAndNewlines),
                                compassPlayer: compassPlayer,
                                waveTileMode: mode
                            )
                            viewModel.startNewMatch(configuration: config)
                        } label: {
                            Label("Start Journey", systemImage: "play.fill")
                                .font(.headline)
                                .frame(minWidth: 190)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(TwinTrailsTheme.purplePrimary)
                        .controlSize(.large)
                    }
                    .padding(.bottom, 20)
                }
                .padding(24)
            }
        }
        .onAppear {
            purpleName = viewModel.configuration.purpleName
            greenName = viewModel.configuration.greenName
            compassPlayer = viewModel.configuration.compassPlayer
        }
    }

    private func playerCard(color: PlayerColor, name: Binding<String>, subtitle: String) -> some View {
        let isCompass = compassPlayer == color
        let primary = TwinTrailsTheme.primaryColor(for: color)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                SVGAssetView(SVGAssetName.meeple(color: color, character: .pilgrim))
                    .frame(width: 34, height: 34)
                Text(color.displayName + " Set")
                    .font(.headline)
                    .foregroundStyle(primary)
                Spacer()
                Button {
                    compassPlayer = color
                } label: {
                    HStack(spacing: 4) {
                        SVGAssetView(.iconCompass).frame(width: 18, height: 18)
                        Text(isCompass ? "1st Player" : "Set 1st")
                            .font(.caption.bold())
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(isCompass ? primary : TwinTrailsTheme.subtleBorder.opacity(0.25), in: Capsule())
                    .foregroundStyle(isCompass ? .white : TwinTrailsTheme.sumiInk)
                }
                .buttonStyle(.plain)
            }

            TextField("\(color.displayName) Traveler Name", text: name)
                .textFieldStyle(.roundedBorder)

            Text("Paintings: \(subtitle)")
                .font(.caption)
                .foregroundStyle(TwinTrailsTheme.mutedInk)
        }
        .padding(14)
        .background(TwinTrailsTheme.tintColor(for: color).opacity(0.55), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isCompass ? primary : primary.opacity(0.3), lineWidth: isCompass ? 2 : 1)
        )
    }

    private func wavePickerCard(kind: WaveTileKind, side: Binding<WaveTileSide>) -> some View {
        let powerA = WaveTilePower.forTile(kind: kind, side: .sideA)
        let powerB = WaveTilePower.forTile(kind: kind, side: .sideB)
        let activePower = side.wrappedValue == .sideA ? powerA : powerB
        return VStack(spacing: 8) {
            SVGAssetView(SVGAssetName.wave(activePower))
                .frame(width: 58, height: 58)
            Picker(kind.character.displayName, selection: side) {
                Text(powerA.title).tag(WaveTileSide.sideA)
                Text(powerB.title).tag(WaveTileSide.sideB)
            }
            .labelsHidden()
            .pickerStyle(.menu)
            Text(activePower.summary)
                .font(.caption2)
                .foregroundStyle(TwinTrailsTheme.mutedInk)
                .multilineTextAlignment(.center)
                .frame(minHeight: 38)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(TwinTrailsTheme.washiBackground.opacity(0.75), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(TwinTrailsTheme.subtleBorder.opacity(0.7), lineWidth: 1))
    }
}
