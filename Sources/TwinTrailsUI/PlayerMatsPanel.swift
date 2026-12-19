import SwiftUI
import TwinTrailsEngine

public struct PlayerMatsPanel: View {
    let state: GameState
    let color: PlayerColor

    public init(state: GameState, color: PlayerColor) {
        self.state = state
        self.color = color
    }

    public var body: some View {
        let player = state.player(color)
        let primary = TwinTrailsTheme.primaryColor(for: color)
        let isActing = state.currentActor == color
        let scores = player.scoreBreakdown

        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                // Player Header Card
                let holdsHotSpring = state.hotSpringOwner == .player(color)
                let hotSpringReady = holdsHotSpring && state.hotSpringEligiblePlayerThisTurn == color

                HStack(spacing: 8) {
                    SVGAssetView(SVGAssetName.playerAvatar(for: color, avatar: state.configuration.avatar(for: color)))
                        .frame(width: 36, height: 36)
                        .shadow(color: Color.black.opacity(0.12), radius: 2, y: 1)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 4) {
                            Text(state.configuration.name(for: color))
                                .font(.headline)
                                .foregroundStyle(primary)
                                .lineLimit(1)
                            if state.configuration.compassPlayer == color {
                                SVGAssetView(.iconCompass)
                                    .frame(width: 14, height: 14)
                                    .help("Compass First Player")
                            }
                        }
                        Text(isActing ? "Acting Now" : (state.activePlayer == color ? "Active Roller" : "Waiting"))
                            .font(.caption2.bold())
                            .foregroundStyle(isActing ? TwinTrailsTheme.vermilion : TwinTrailsTheme.mutedInk)
                    }
                    Spacer(minLength: 4)

                    // Dedicated Hot Spring Token Placeholder in the Player Profile Header
                    ZStack(alignment: .bottom) {
                        ZStack {
                            Circle()
                                .fill(TwinTrailsTheme.cardSurface.opacity(0.82))
                                .overlay(
                                    Circle()
                                        .stroke(
                                            TwinTrailsTheme.vermilion.opacity(holdsHotSpring ? 0.85 : 0.42),
                                            style: holdsHotSpring
                                                ? StrokeStyle(lineWidth: 1.5)
                                                : StrokeStyle(lineWidth: 1.3, dash: [4, 3])
                                        )
                                )

                            if holdsHotSpring {
                                SVGAssetView(.tokenHotSpring)
                                    .frame(width: 40, height: 40)
                                    .shadow(color: TwinTrailsTheme.vermilion.opacity(0.32), radius: 2.5, y: 1.2)
                                    .transition(.scale(scale: 0.7).combined(with: .opacity))
                            } else {
                                SVGAssetView(.tokenHotSpring)
                                    .frame(width: 20, height: 20)
                                    .opacity(0.22)
                                    .saturation(0.3)
                            }
                        }
                        .frame(width: 46, height: 46)

                        if holdsHotSpring {
                            Text(hotSpringReady ? "Ready" : "Next Turn")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(
                                    Capsule()
                                        .fill(hotSpringReady ? TwinTrailsTheme.vermilion : TwinTrailsTheme.mutedInk)
                                )
                                .offset(y: 5)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .padding(.bottom, 2)
                    .animation(.spring(response: 0.36, dampingFraction: 0.68), value: holdsHotSpring)
                    .help(
                        holdsHotSpring
                            ? (hotSpringReady
                                ? "Hot Spring Token Ready — spend after any die this turn to repeat that die"
                                : "Hot Spring Token Held — usable starting on your next turn")
                            : "Hot Spring Token Slot — land on Moonlight Onsen to claim or steal"
                    )

                    // Live VP Pill
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("\(scores.total)")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(primary)
                        Text("VP")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(TwinTrailsTheme.mutedInk)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(TwinTrailsTheme.cardSurface, in: RoundedRectangle(cornerRadius: 8))
                }
                .padding(10)
                .background(TwinTrailsTheme.tintColor(for: color).opacity(0.94), in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isActing ? primary : primary.opacity(0.42), lineWidth: isActing ? 2.5 : 1)
                )
                .shadow(color: Color.black.opacity(0.06), radius: 4, y: 2)

                // 1. Pilgrim Mat
                pilgrimMat(player: player, primary: primary)

                // 2. Merchant Mat
                merchantMat(player: player, primary: primary)

                // 3. Artist Mat
                artistMat(player: player, primary: primary)
            }
            .padding(10)
        }
        .background(PlayerPanelBackdropView(color: color))
    }

    // MARK: - Pilgrim Mat

    private func pilgrimMat(player: PlayerState, primary: Color) -> some View {
        let wave = ownedWave(.pilgrim)
        return VStack(alignment: .leading, spacing: 6) {
            characterCardHeader(
                character: .pilgrim,
                title: "Pilgrim",
                pillarLabel: "Faith \(player.faithPoints) VP",
                wave: wave,
                primary: primary
            )

            // Temple 1..9
            HStack(spacing: 4) {
                SVGAssetView(.iconTemple).frame(width: 20, height: 20)
                ForEach(1...BoardTopology.templeMax, id: \.self) { step in
                    let active = step == player.templeTrack
                    let passed = step < player.templeTrack
                    Text("\(step)")
                        .font(.system(size: 11, weight: active ? .bold : .medium, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: 24)
                        .background(
                            active ? primary : (passed ? primary.opacity(0.22) : TwinTrailsTheme.washiBackground),
                            in: RoundedRectangle(cornerRadius: 5)
                        )
                        .foregroundStyle(active ? .white : TwinTrailsTheme.sumiInk)
                }
            }

            // Garden 1..6
            HStack(spacing: 4) {
                SVGAssetView(.iconGarden).frame(width: 20, height: 20)
                ForEach(1...BoardTopology.gardenMax, id: \.self) { step in
                    let active = step == player.gardenTrack
                    let passed = step < player.gardenTrack
                    Text("\(step)")
                        .font(.system(size: 11, weight: active ? .bold : .medium, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: 24)
                        .background(
                            active ? TwinTrailsTheme.greenPrimary : (passed ? TwinTrailsTheme.greenPrimary.opacity(0.22) : TwinTrailsTheme.washiBackground),
                            in: RoundedRectangle(cornerRadius: 5)
                        )
                        .foregroundStyle(active ? .white : TwinTrailsTheme.sumiInk)
                }
            }
        }
        .padding(9)
        .background(TwinTrailsTheme.cardSurface.opacity(0.94), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(TwinTrailsTheme.subtleBorder.opacity(0.78), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.05), radius: 3, y: 1.5)
    }

    // MARK: - Merchant Mat

    private func merchantMat(player: PlayerState, primary: Color) -> some View {
        let wave = ownedWave(.merchant)
        let capacity = state.wareCapacity(for: color)
        return VStack(alignment: .leading, spacing: 6) {
            characterCardHeader(
                character: .merchant,
                title: "Merchant",
                pillarLabel: "Commerce \(player.commercePoints) VP",
                wave: wave,
                primary: primary
            )

            // Ware Storage Slots (5 or 6) — roomy, easy-to-read medallions
            HStack(spacing: 6) {
                ForEach(0..<capacity, id: \.self) { idx in
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(TwinTrailsTheme.washiBackground)
                            .frame(height: 50)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(TwinTrailsTheme.subtleBorder.opacity(0.85), style: StrokeStyle(lineWidth: 1.2, dash: [4, 2]))
                            )
                        if idx < player.wares.count {
                            SVGAssetView(SVGAssetName.ware(player.wares[idx]))
                                .frame(width: 42, height: 42)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: player.wares)

            // Irregular Overlapping Japanese Coin Pile (every 10 coins forges 1 Gold Bar)
            MerchantCoinPileView(
                coins: player.coins,
                goldSlabs: player.goldSlabs,
                playerColor: color
            )

            // 6 Hand-Forged Gold Bar Slots (5, 10, 18, 26, 35, 45)
            MerchantGoldBarsRow(
                goldSlabs: player.goldSlabs,
                playerColor: color
            )
        }
        .padding(9)
        .background(TwinTrailsTheme.cardSurface.opacity(0.94), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(TwinTrailsTheme.subtleBorder.opacity(0.78), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.05), radius: 3, y: 1.5)
    }

    // MARK: - Artist Mat

    private func artistMat(player: PlayerState, primary: Color) -> some View {
        let wave = ownedWave(.artist)
        let firstFaceUp = player.firstFaceUpPaintingIndex
        return VStack(alignment: .leading, spacing: 6) {
            characterCardHeader(
                character: .artist,
                title: "Artist",
                pillarLabel: "Culture \(player.culturePoints) VP",
                wave: wave,
                primary: primary
            )

            // 2x5 Painting Grid (strict reading order) — large crisp woodblock tiles!
            VStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: 6) {
                        ForEach(0..<5, id: \.self) { col in
                            let idx = row * 5 + col
                            let tile = player.paintingTiles[idx]
                            let vp = BoardTopology.artistSlotPoints[idx]
                            let isFirstFaceUp = firstFaceUp == idx

                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(tile.state == .gifted ? TwinTrailsTheme.gold.opacity(0.24) : TwinTrailsTheme.washiBackground)
                                    .frame(height: 56)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(
                                                isFirstFaceUp ? TwinTrailsTheme.vermilion : TwinTrailsTheme.subtleBorder.opacity(0.75),
                                                lineWidth: isFirstFaceUp ? 2.4 : 1.2
                                            )
                                    )

                                switch tile.state {
                                case .faceDown:
                                    SVGAssetView(.paintingBack)
                                        .frame(width: 48, height: 48)
                                case .faceUp:
                                    SVGAssetView(SVGAssetName.landscape(tile.landscape))
                                        .frame(width: 50, height: 50)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                        .help("\(tile.landscape.displayName) Painting (Face Up\(isFirstFaceUp ? " — Next to Gift" : ""))")
                                case .gifted:
                                    VStack(spacing: 0) {
                                        Text("\(vp)")
                                            .font(.system(size: 16, weight: .bold, design: .rounded))
                                            .foregroundStyle(TwinTrailsTheme.sumiInk)
                                        Text("VP")
                                            .font(.system(size: 9, weight: .semibold))
                                            .foregroundStyle(TwinTrailsTheme.mutedInk)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .animation(.easeInOut(duration: 0.25), value: player.paintingTiles)
        }
        .padding(9)
        .background(TwinTrailsTheme.cardSurface.opacity(0.94), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(TwinTrailsTheme.subtleBorder.opacity(0.78), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.05), radius: 3, y: 1.5)
    }

    private func ownedWave(_ kind: WaveTileKind) -> WaveTileState? {
        state.waveTiles.first(where: { $0.kind == kind && $0.owner == .player(color) })
    }

    private var waveTilesEnabled: Bool {
        state.configuration.waveTileMode != .disabled
    }

    private func characterCardHeader(
        character: CharacterType,
        title: String,
        pillarLabel: String,
        wave: WaveTileState?,
        primary: Color
    ) -> some View {
        HStack(alignment: .top, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                SVGAssetView(SVGAssetName.meeple(color: color, character: character))
                    .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.bold())
                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                    Text(pillarLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(primary)
                    if let wave {
                        Text(wave.power.title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(TwinTrailsTheme.coastalBlue)
                            .lineLimit(1)
                    } else if waveTilesEnabled {
                        Text("No Wave tile")
                            .font(.caption2)
                            .foregroundStyle(TwinTrailsTheme.mutedInk.opacity(0.7))
                            .lineLimit(1)
                    }
                }
            }
            .padding(.top, 2)

            Spacer(minLength: 6)

            if waveTilesEnabled {
                waveSlotPlaceholder(wave)
            }
        }
    }

    private func waveSlotPlaceholder(_ tile: WaveTileState?) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(red: 0.922, green: 0.957, blue: 0.969).opacity(0.75))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(
                            Color(red: 0.325, green: 0.486, blue: 0.569).opacity(tile == nil ? 0.58 : 0.35),
                            style: StrokeStyle(lineWidth: 1.4, dash: [4, 3])
                        )
                )

            if let tile {
                SVGAssetView(SVGAssetName.wave(tile.power))
                    .frame(width: 56, height: 56)
                    .shadow(color: Color.black.opacity(0.18), radius: 2.5, y: 1.5)
                    .transition(.scale(scale: 0.72).combined(with: .opacity))
                    .help("\(tile.power.title): \(tile.power.summary)")
            } else {
                SVGAssetView(.iconSeashore)
                    .frame(width: 24, height: 24)
                    .opacity(0.28)
                    .help("Wave Tile Slot — claim at a Seashore to place your \(color.displayName) Wave tile here")
            }
        }
        .frame(width: 62, height: 62)
        .animation(.spring(response: 0.36, dampingFraction: 0.68), value: tile?.power)
    }
}
