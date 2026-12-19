import SwiftUI
import TwinTrailsEngine

public struct SetupView: View {
    @Bindable var viewModel: GameSessionViewModel

    @State private var purpleName: String = "Purple"
    @State private var greenName: String = "Green"
    @State private var purpleAvatar: PlayerAvatar = .ronin
    @State private var greenAvatar: PlayerAvatar = .samurai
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
                                avatar: $purpleAvatar,
                                subtitle: "3 Moon · 3 Waterfall · 2 Mountain · 2 Bamboo"
                            )
                            playerCard(
                                color: .green,
                                name: $greenName,
                                avatar: $greenAvatar,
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
                                purpleAvatar: purpleAvatar,
                                greenAvatar: greenAvatar,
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
