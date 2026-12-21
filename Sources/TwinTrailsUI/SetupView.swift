import SwiftUI
import TwinTrailsEngine

public struct SetupView: View {
    @Bindable var viewModel: GameSessionViewModel

    @State private var purpleName: String = "Purple"
    @State private var greenName: String = "Green"
    @State private var purpleAvatar: PlayerAvatar = .ronin
    @State private var greenAvatar: PlayerAvatar = .samurai
    @State private var purpleController: PlayerControllerKind = .human
    @State private var greenController: PlayerControllerKind = .human
    @State private var purpleAIDifficulty: AIDifficulty = .tabibito
    @State private var greenAIDifficulty: AIDifficulty = .tabibito
    @State private var compassPlayer: PlayerColor = .purple
    @State private var avatarPickerTarget: AvatarPickerTarget?
    @State private var waveModeSelection: WaveModeTab = .random

    private struct AvatarPickerTarget: Identifiable {
        let color: PlayerColor
        var id: PlayerColor { color }
    }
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

    /// Builds a `MatchConfiguration` from Setup screen selections, preserving default `Human` vs `Human` pass-and-play.
    public static func makeConfiguration(
        purpleName: String = "Purple",
        greenName: String = "Green",
        purpleAvatar: PlayerAvatar = .ronin,
        greenAvatar: PlayerAvatar = .samurai,
        purpleController: PlayerControllerKind = .human,
        greenController: PlayerControllerKind = .human,
        purpleAIDifficulty: AIDifficulty = .tabibito,
        greenAIDifficulty: AIDifficulty = .tabibito,
        compassPlayer: PlayerColor = .purple,
        waveTileMode: WaveTileMode = .random
    ) -> MatchConfiguration {
        MatchConfiguration(
            purpleName: purpleName.trimmingCharacters(in: .whitespacesAndNewlines),
            greenName: greenName.trimmingCharacters(in: .whitespacesAndNewlines),
            purpleAvatar: purpleAvatar,
            greenAvatar: greenAvatar,
            purpleController: purpleController,
            greenController: greenController,
            purpleAIDifficulty: purpleAIDifficulty,
            greenAIDifficulty: greenAIDifficulty,
            compassPlayer: compassPlayer,
            waveTileMode: waveTileMode
        )
    }

    public var body: some View {
        ZStack {
            CenterStageBackdropView().ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer(minLength: 4)

                // Compact Editorial Header
                HStack(spacing: 14) {
                    HStack(spacing: 8) {
                        SVGAssetView(.meeplePurplePilgrim).frame(width: 38, height: 38)
                        SVGAssetView(.iconCompass).frame(width: 34, height: 34)
                        SVGAssetView(.meepleGreenArtist).frame(width: 38, height: 38)
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text("Twin Trails")
                            .font(.system(size: 32, weight: .bold, design: .serif))
                            .foregroundStyle(TwinTrailsTheme.sumiInk)
                        Text("A Journey for Two")
                            .font(.system(size: 14, weight: .medium, design: .serif))
                            .foregroundStyle(TwinTrailsTheme.mutedInk)
                    }

                    Spacer()

                    if viewModel.hasSavedMatch {
                        HStack(spacing: 12) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.title3)
                                .foregroundStyle(TwinTrailsTheme.vermilion)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Unfinished Journey")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(TwinTrailsTheme.sumiInk)
                                Text("Pick up where you left off.")
                                    .font(.caption)
                                    .foregroundStyle(TwinTrailsTheme.mutedInk)
                            }
                            Button("Resume") {
                                viewModel.resumeSavedMatch()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(TwinTrailsTheme.vermilion)
                            .controlSize(.regular)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(TwinTrailsTheme.cardSurface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(TwinTrailsTheme.vermilion.opacity(0.45), lineWidth: 1.5)
                        )
                    }
                }
                .frame(maxWidth: 960)

                if viewModel.setAsideSaveURL != nil {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(TwinTrailsTheme.vermilion)
                        Text("The last automatic save was set aside after an interrupted launch.")
                            .font(.callout)
                            .foregroundStyle(TwinTrailsTheme.sumiInk)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(TwinTrailsTheme.cardSurface, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(TwinTrailsTheme.vermilion.opacity(0.4), lineWidth: 1))
                    .frame(maxWidth: 960)
                }

                // Row 1: Travelers & Compass First Player
                VStack(alignment: .leading, spacing: 12) {
                    Label("Travelers & Compass First Player", systemImage: "person.2.fill")
                        .font(.headline)
                        .foregroundStyle(TwinTrailsTheme.sumiInk)

                    HStack(spacing: 16) {
                        playerCard(
                            color: .purple,
                            name: $purpleName,
                            avatar: $purpleAvatar,
                            controller: $purpleController,
                            difficulty: $purpleAIDifficulty,
                            subtitle: "3 Moon · 3 Waterfall · 2 Mountain · 2 Bamboo"
                        )
                        playerCard(
                            color: .green,
                            name: $greenName,
                            avatar: $greenAvatar,
                            controller: $greenController,
                            difficulty: $greenAIDifficulty,
                            subtitle: "2 Moon · 2 Waterfall · 3 Mountain · 3 Bamboo"
                        )
                    }
                }
                .padding(16)
                .background(TwinTrailsTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(TwinTrailsTheme.subtleBorder, lineWidth: 1))
                .frame(maxWidth: 960)

                // Row 2: Wave Tiles Module + Sound & Island Ambience Side-by-Side
                HStack(alignment: .top, spacing: 16) {
                    // Wave Tile Configuration Card
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            Label("Wave Tiles", systemImage: "water.waves")
                                .font(.headline)
                                .foregroundStyle(TwinTrailsTheme.sumiInk)
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Picker("Wave Mode", selection: $waveModeSelection) {
                                ForEach(WaveModeTab.allCases) { tab in
                                    Text(tab.rawValue).tag(tab)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: 280)
                        }

                        switch waveModeSelection {
                        case .random:
                            Text("Each of the 3 double-sided Wave tiles will be placed on a random side at the start of the journey.")
                                .font(.subheadline)
                                .foregroundStyle(TwinTrailsTheme.mutedInk)
                                .fixedSize(horizontal: false, vertical: true)
                        case .disabled:
                            Text("Play without Wave tiles. The 3 Wave ocean slots remain empty and Seashore spaces have no effect.")
                                .font(.subheadline)
                                .foregroundStyle(TwinTrailsTheme.mutedInk)
                                .fixedSize(horizontal: false, vertical: true)
                        case .manual:
                            HStack(spacing: 10) {
                                wavePickerCard(kind: .pilgrim, side: $pilgrimSide)
                                wavePickerCard(kind: .merchant, side: $merchantSide)
                                wavePickerCard(kind: .artist, side: $artistSide)
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(TwinTrailsTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(TwinTrailsTheme.subtleBorder, lineWidth: 1))

                    // Sound & Island Ambience Card
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: viewModel.audioSymbolName)
                                .frame(width: 22, alignment: .center)
                            Text("Sound & Ambience")
                        }
                        .font(.headline)
                        .foregroundStyle(viewModel.isAllAudioMuted ? TwinTrailsTheme.mutedInk : TwinTrailsTheme.coastalBlue)
                        .lineLimit(1)

                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Sound Effects")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(TwinTrailsTheme.sumiInk)
                                Text("Dice, meeples, coins & chimes")
                                    .font(.caption2)
                                    .foregroundStyle(TwinTrailsTheme.mutedInk)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Toggle("Sound Effects", isOn: $viewModel.isSoundEffectsEnabled)
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.small)
                                .tint(TwinTrailsTheme.coastalBlue)
                        }

                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Island Ambience")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(TwinTrailsTheme.sumiInk)
                                Text("Mountain, stream & coast loop")
                                    .font(.caption2)
                                    .foregroundStyle(TwinTrailsTheme.mutedInk)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Toggle("Island Ambience", isOn: $viewModel.isAmbienceEnabled)
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.small)
                                .tint(TwinTrailsTheme.coastalBlue)
                        }

                        Spacer(minLength: 0)

                        HStack(spacing: 6) {
                            Circle()
                                .fill(viewModel.isAllAudioMuted ? TwinTrailsTheme.mutedInk.opacity(0.45) : TwinTrailsTheme.greenPrimary)
                                .frame(width: 7, height: 7)
                            Text(viewModel.audioStatusText)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(viewModel.isAllAudioMuted ? TwinTrailsTheme.mutedInk : TwinTrailsTheme.greenPrimary)
                                .lineLimit(1)
                        }
                    }
                    .padding(16)
                    .frame(width: 290, alignment: .topLeading)
                    .frame(maxHeight: .infinity, alignment: .topLeading)
                    .background(TwinTrailsTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(TwinTrailsTheme.subtleBorder, lineWidth: 1))
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 960)

                // Row 3: Primary Actions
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
                        let config = Self.makeConfiguration(
                            purpleName: purpleName,
                            greenName: greenName,
                            purpleAvatar: purpleAvatar,
                            greenAvatar: greenAvatar,
                            purpleController: purpleController,
                            greenController: greenController,
                            purpleAIDifficulty: purpleAIDifficulty,
                            greenAIDifficulty: greenAIDifficulty,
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

                Spacer(minLength: 4)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            purpleName = viewModel.configuration.purpleName
            greenName = viewModel.configuration.greenName
            purpleController = viewModel.configuration.purpleController
            greenController = viewModel.configuration.greenController
            purpleAIDifficulty = viewModel.configuration.purpleAIDifficulty
            greenAIDifficulty = viewModel.configuration.greenAIDifficulty
            compassPlayer = viewModel.configuration.compassPlayer
            switch viewModel.configuration.waveTileMode {
            case .random:
                waveModeSelection = .random
            case .disabled:
                waveModeSelection = .disabled
            case .manual(let p, let m, let a):
                waveModeSelection = .manual
                pilgrimSide = p
                merchantSide = m
                artistSide = a
            }
            let randomPair = PlayerAvatar.randomDistinctPair()
            purpleAvatar = randomPair.purple
            greenAvatar = randomPair.green
        }
        .sheet(item: $avatarPickerTarget) { target in
            AvatarPickerModal(
                color: target.color,
                playerName: target.color == .purple
                    ? (purpleName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Purple" : purpleName)
                    : (greenName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Green" : greenName),
                selection: target.color == .purple ? $purpleAvatar : $greenAvatar
            )
        }
    }

    private func playerCard(
        color: PlayerColor,
        name: Binding<String>,
        avatar: Binding<PlayerAvatar>,
        controller: Binding<PlayerControllerKind>,
        difficulty: Binding<AIDifficulty>,
        subtitle: String
    ) -> some View {
        let isCompass = compassPlayer == color
        let primary = TwinTrailsTheme.primaryColor(for: color)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    avatarPickerTarget = AvatarPickerTarget(color: color)
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        SVGAssetView(SVGAssetName.playerAvatar(for: color, avatar: avatar.wrappedValue))
                            .frame(width: 48, height: 48)
                            .shadow(color: Color.black.opacity(0.14), radius: 2.5, y: 1)

                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(.white)
                            .frame(width: 19, height: 19)
                            .background(primary, in: Circle())
                            .overlay(Circle().stroke(TwinTrailsTheme.cardSurface, lineWidth: 2))
                            .shadow(color: Color.black.opacity(0.22), radius: 1.5, y: 1)
                            .offset(x: 3, y: 3)
                    }
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Choose \(color.displayName) Avatar (\(avatar.wrappedValue.displayName))")

                VStack(alignment: .leading, spacing: 1) {
                    Text(color.displayName + " Set")
                        .font(.headline)
                        .foregroundStyle(primary)
                    Text(avatar.wrappedValue.displayName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(TwinTrailsTheme.mutedInk)
                }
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

            HStack(spacing: 10) {
                Picker("\(color.displayName) Controller", selection: controller) {
                    Text("Human").tag(PlayerControllerKind.human)
                    Text("AI").tag(PlayerControllerKind.ai)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 132)
                .accessibilityLabel("\(color.displayName) controller type")

                if controller.wrappedValue == .ai {
                    Picker("\(color.displayName) AI Difficulty", selection: difficulty) {
                        ForEach(AIDifficulty.allCases) { level in
                            Text(level.menuTitle).tag(level)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel("\(color.displayName) AI difficulty")
                } else {
                    Text("Local player")
                        .font(.caption)
                        .foregroundStyle(TwinTrailsTheme.mutedInk)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(height: 26)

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

// MARK: - Avatar Picker Modal

private struct AvatarPickerModal: View {
    @Environment(\.dismiss) private var dismiss

    let color: PlayerColor
    let playerName: String
    @Binding var selection: PlayerAvatar

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 4)

    var body: some View {
        let primary = TwinTrailsTheme.primaryColor(for: color)

        VStack(spacing: 18) {
            HStack(spacing: 12) {
                SVGAssetView(SVGAssetName.playerAvatar(for: color, avatar: selection))
                    .frame(width: 44, height: 44)
                    .shadow(color: Color.black.opacity(0.14), radius: 2.5, y: 1)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Choose Avatar · \(playerName)")
                        .font(.headline)
                        .foregroundStyle(primary)
                    Text("Select a stylized traveler portrait for this match.")
                        .font(.caption)
                        .foregroundStyle(TwinTrailsTheme.mutedInk)
                }

                Spacer()

                Button {
                    let others = PlayerAvatar.allCases.filter { $0 != selection }
                    if let pick = others.randomElement() {
                        selection = pick
                    }
                } label: {
                    Label("Random", systemImage: "shuffle")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
            }

            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(PlayerAvatar.allCases) { option in
                    let isSelected = selection == option
                    Button {
                        selection = option
                        dismiss()
                    } label: {
                        VStack(spacing: 6) {
                            SVGAssetView(SVGAssetName.playerAvatar(for: color, avatar: option))
                                .frame(width: 68, height: 68)
                                .shadow(color: Color.black.opacity(0.14), radius: 2.5, y: 1)
                            Text(option.displayName)
                                .font(.caption.bold())
                                .foregroundStyle(isSelected ? primary : TwinTrailsTheme.sumiInk)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(isSelected ? TwinTrailsTheme.tintColor(for: color) : TwinTrailsTheme.cardSurface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(isSelected ? primary : TwinTrailsTheme.subtleBorder.opacity(0.7), lineWidth: isSelected ? 2.5 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack {
                Spacer()
                Button("Close") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.cancelAction)
            }
        }
        .padding(22)
        .frame(width: 470)
        .background(TwinTrailsTheme.washiBackground)
    }
}
