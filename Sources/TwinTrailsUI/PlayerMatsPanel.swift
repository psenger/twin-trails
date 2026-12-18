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
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        SVGAssetView(SVGAssetName.meeple(color: color, character: .pilgrim))
                            .frame(width: 26, height: 26)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 4) {
                                Text(state.configuration.name(for: color))
                                    .font(.headline)
                                    .foregroundStyle(primary)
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
                        Spacer()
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

                    // Hot Spring Status Row (when held by this player)
                    if state.hotSpringOwner == .player(color) {
                        let eligible = state.hotSpringEligiblePlayerThisTurn == color
                        HStack(spacing: 4) {
                            SVGAssetView(.tokenHotSpring).frame(width: 16, height: 16)
                            Text(eligible ? "Onsen Ready" : "Onsen Next Turn")
                                .font(.caption2.bold())
                                .foregroundStyle(TwinTrailsTheme.vermilion)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(TwinTrailsTheme.vermilion.opacity(0.14), in: Capsule())
                    }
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
            HStack {
                SVGAssetView(SVGAssetName.meeple(color: color, character: .pilgrim))
                    .frame(width: 18, height: 18)
                Text("Pilgrim · Faith \(player.faithPoints)")
                    .font(.caption.bold())
                    .foregroundStyle(TwinTrailsTheme.sumiInk)
                Spacer()
                waveBadge(wave)
            }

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
            HStack {
                SVGAssetView(SVGAssetName.meeple(color: color, character: .merchant))
                    .frame(width: 18, height: 18)
                Text("Merchant · Commerce \(player.commercePoints)")
                    .font(.caption.bold())
                    .foregroundStyle(TwinTrailsTheme.sumiInk)
                Spacer()
                waveBadge(wave)
            }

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

            // Coins Tracker (every 10 coins converts into 1 Gold Slab)
            HStack(spacing: 6) {
                SVGAssetView(player.coins >= 5 ? .tokenCoin5 : .tokenCoin1)
                    .frame(width: 18, height: 18)
                Text("\(player.coins) coin\(player.coins == 1 ? "" : "s")")
                    .font(.caption.bold())
                    .foregroundStyle(TwinTrailsTheme.sumiInk)
                    .monospacedDigit()
                Spacer(minLength: 4)
                HStack(spacing: 3) {
                    ForEach(0..<10, id: \.self) { idx in
                        Circle()
                            .fill(idx < min(player.coins, 10) ? TwinTrailsTheme.gold : TwinTrailsTheme.subtleBorder.opacity(0.45))
                            .frame(width: 7, height: 7)
                    }
                }
                .help("Every 10 coins automatically converts into 1 Gold Slab")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(TwinTrailsTheme.washiBackground, in: RoundedRectangle(cornerRadius: 7))
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .stroke(TwinTrailsTheme.gold.opacity(0.35), lineWidth: 1)
            )

            // 6 Gold Slab Slots (5, 10, 18, 26, 35, 45)
            HStack(spacing: 4) {
                ForEach(0..<BoardTopology.goldSlabPoints.count, id: \.self) { idx in
                    let filled = idx < player.goldSlabs
                    let pts = BoardTopology.goldSlabPoints[idx]
                    VStack(spacing: 2) {
                        Text("\(pts)")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .foregroundStyle(filled ? TwinTrailsTheme.vermilion : TwinTrailsTheme.mutedInk)
                        ZStack {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(TwinTrailsTheme.washiBackground)
                                .frame(height: 28)
                                .overlay(RoundedRectangle(cornerRadius: 5).stroke(TwinTrailsTheme.gold.opacity(0.65), lineWidth: 1.2))
                            if filled {
                                SVGAssetView(.tokenGoldSlab)
                                    .frame(width: 38, height: 24)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.7), value: player.goldSlabs)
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
            HStack {
                SVGAssetView(SVGAssetName.meeple(color: color, character: .artist))
                    .frame(width: 18, height: 18)
                Text("Artist · Culture \(player.culturePoints)")
                    .font(.caption.bold())
                    .foregroundStyle(TwinTrailsTheme.sumiInk)
                Spacer()
                waveBadge(wave)
            }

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

    @ViewBuilder
    private func waveBadge(_ tile: WaveTileState?) -> some View {
        if let tile {
            HStack(spacing: 3) {
                SVGAssetView(SVGAssetName.wave(tile.power)).frame(width: 18, height: 18)
                Text(tile.power.title.components(separatedBy: " ").first ?? "")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(TwinTrailsTheme.coastalBlue)
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(TwinTrailsTheme.coastalBlue.opacity(0.12), in: Capsule())
            .help("\(tile.power.title): \(tile.power.summary)")
        }
    }
}
