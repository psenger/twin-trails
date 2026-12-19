import SwiftUI
import TwinTrailsEngine

public struct DiceDraftAndActionView: View {
    @Bindable var viewModel: GameSessionViewModel
    let state: GameState

    @State private var selectedDrawnWareIndices: Set<Int> = []
    @State private var selectedSellQuantity: Int = 1

    public init(viewModel: GameSessionViewModel, state: GameState) {
        self.viewModel = viewModel
        self.state = state
    }

    private let actionBannerHeight: CGFloat = 88

    public var body: some View {
        VStack(spacing: 8) {
            ZStack {
                if let handoff = viewModel.handoffPrompt {
                    handoffBanner(handoff)
                } else {
                    contextualActionPanel
                }
            }
            .frame(maxWidth: .infinity, minHeight: actionBannerHeight, maxHeight: actionBannerHeight)

            diceTray
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(TwinTrailsTheme.cardSurface)
        .overlay(Rectangle().frame(height: 1).foregroundStyle(TwinTrailsTheme.subtleBorder), alignment: .top)
        .onChange(of: state.phase) { _, newPhase in
            selectedDrawnWareIndices = []
            if case .awaitingSpaceAction(_, .coastalTownSellWares(_, _, _, let maxQty), _, _) = newPhase {
                selectedSellQuantity = maxQty
            }
        }
    }

    // MARK: - Pass-the-Mac Handoff Banner

    private func handoffBanner(_ handoff: HandoffPrompt) -> some View {
        let primary = TwinTrailsTheme.primaryColor(for: handoff.nextPlayer)
        return HStack(spacing: 14) {
            SVGAssetView(SVGAssetName.playerAvatar(for: handoff.nextPlayer, avatar: state.configuration.avatar(for: handoff.nextPlayer)))
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(handoff.title)
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                Text(handoff.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.92))
            }
            Spacer()
            Button("I'm Ready") {
                viewModel.dismissHandoff()
            }
            .buttonStyle(ActionTrayButtonStyle(role: .primary(background: .white, foreground: primary)))
            .keyboardShortcut(.return, modifiers: [])
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(primary, in: RoundedRectangle(cornerRadius: 12))
    }

    /// Shared container matching the active Player Header Card's border color, 2.5pt thickness, shadow, and player avatar.
    private func playerActionBanner<Content: View>(
        for color: PlayerColor,
        fill: Color? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let primary = TwinTrailsTheme.primaryColor(for: color)
        return HStack(spacing: 12) {
            SVGAssetView(SVGAssetName.playerAvatar(for: color, avatar: state.configuration.avatar(for: color)))
                .frame(width: 40, height: 40)
                .shadow(color: Color.black.opacity(0.12), radius: 2, y: 1)
            content()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            fill ?? TwinTrailsTheme.tintColor(for: color).opacity(0.94),
            in: RoundedRectangle(cornerRadius: 12)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(primary, lineWidth: 2.5)
        )
        .shadow(color: Color.black.opacity(0.06), radius: 4, y: 2)
    }

    // MARK: - Contextual Action Drawer

    @ViewBuilder
    private var contextualActionPanel: some View {
        switch state.phase {
        case .awaitingRoll(let active):
            let name = state.configuration.name(for: active)
            playerActionBanner(for: active) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(name)'s Turn \(state.turnNumber)")
                        .font(.headline)
                        .foregroundStyle(TwinTrailsTheme.primaryColor(for: active))
                        .lineLimit(1)
                    Text("Roll all 3 character dice to begin the draft.")
                        .font(.subheadline)
                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Button {
                    viewModel.perform(.rollDice)
                } label: {
                    Label("Roll 3 Dice", systemImage: "dice.fill")
                }
                .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.primaryColor(for: active))))
                .keyboardShortcut(.space, modifiers: [])
            }

        case .awaitingDieSelection(let acting, let pickIndex):
            let name = state.configuration.name(for: acting)
            let pickName = pickIndex == 0 ? "1st Pick" : (pickIndex == 1 ? "2nd Pick (Opponent)" : "3rd Pick (Final Die)")
            playerActionBanner(for: acting) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(name) · \(pickName)")
                        .font(.headline)
                        .foregroundStyle(TwinTrailsTheme.primaryColor(for: acting))
                        .lineLimit(1)
                    Text("Choose an available character die below.")
                        .font(.subheadline)
                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                        .lineLimit(1)
                }
                Spacer()
            }

        case .awaitingDestination(let acting, let die, let isHotSpringRepeat):
            let name = state.configuration.name(for: acting)
            let repeatBadge = isHotSpringRepeat ? " · Hot Spring Repeat" : ""
            let stepsText: String = {
                if die.character == .pilgrim {
                    let eff = MovementCalculator.effectivePilgrimSteps(for: acting, dieValue: die.value, in: state)
                    return eff == die.value ? "\(eff) steps clockwise" : "\(eff) steps clockwise (Wave modified)"
                }
                return "\(die.value) step\(die.value == 1 ? "" : "s")"
            }()
            playerActionBanner(for: acting) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(name) · Move \(die.character.displayName)\(repeatBadge)")
                        .font(.headline)
                        .foregroundStyle(TwinTrailsTheme.primaryColor(for: acting))
                        .lineLimit(1)
                    Text("Click a highlighted destination on the island (\(stepsText)).")
                        .font(.subheadline)
                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                        .lineLimit(1)
                }
                Spacer()
            }

        case .awaitingSpaceAction(let acting, let pending, _, _):
            spaceActionCard(acting: acting, pending: pending)

        case .awaitingHotSpringDecision(let acting, let lastDie):
            let name = state.configuration.name(for: acting)
            playerActionBanner(for: acting, fill: TwinTrailsTheme.vermilion.opacity(0.14)) {
                SVGAssetView(.tokenHotSpring).frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(name) · Hot Spring Bonus")
                        .font(.headline)
                        .foregroundStyle(TwinTrailsTheme.vermilion)
                        .lineLimit(1)
                    Text("Spend your Hot Spring token to repeat \(lastDie.character.displayName) (\(lastDie.value))?")
                        .font(.subheadline)
                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                HStack(spacing: 8) {
                    Button("Save for Later") {
                        viewModel.perform(.declineHotSpring)
                    }
                    .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: TwinTrailsTheme.vermilion)))
                    Button("Spend Hot Spring") {
                        viewModel.perform(.spendHotSpring)
                    }
                    .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.vermilion)))
                }
            }

        case .gameOver:
            HStack {
                Text("Journey complete — see final scoring summary.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(TwinTrailsTheme.mutedInk)
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(TwinTrailsTheme.washiBackground, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    @ViewBuilder
    private func spaceActionCard(acting: PlayerColor, pending: PendingSpaceAction) -> some View {
        let primary = TwinTrailsTheme.primaryColor(for: acting)
        let name = state.configuration.name(for: acting)

        switch pending {
        case .pilgrimConfirm(let coastalNodeID):
            let node = state.topology.coastalNode(coastalNodeID)
            let actionTitle: String = {
                switch node.kind {
                case .temple: return "Advance Temple Track (+1)"
                case .garden: return "Advance Garden Track (+1)"
                case .coastalTown(let idx): return "Collect \(state.boutiques[idx].value) Coins"
                case .hotSpring: return "Take Hot Spring Token"
                case .seashore: return "Resolve Seashore"
                }
            }()
            playerActionBanner(for: acting) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(name) · \(node.name)")
                        .font(.headline)
                        .foregroundStyle(primary)
                        .lineLimit(1)
                    Text("Resolve this space or skip its effect.")
                        .font(.subheadline)
                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                HStack(spacing: 8) {
                    Button("Skip") { viewModel.perform(.skipSpaceAction) }
                        .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: primary)))
                    Button(actionTitle) { viewModel.perform(.resolvePilgrimSpace) }
                        .buttonStyle(ActionTrayButtonStyle(role: .primary(background: primary)))
                }
            }

        case .seashoreWaveChoice(let availableKinds):
            let stealing = state.waveTiles.allSatisfy { $0.owner != .board }
            playerActionBanner(for: acting) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(name) · Seashore — \(stealing ? "Steal a Wave tile from opponent" : "Claim an unclaimed Wave tile")")
                        .font(.headline)
                        .foregroundStyle(primary)
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        ForEach(availableKinds, id: \.self) { kind in
                            if let tile = state.waveTiles.first(where: { $0.kind == kind }) {
                                Button {
                                    viewModel.perform(.claimOrStealWaveTile(kind))
                                } label: {
                                    HStack(spacing: 6) {
                                        SVGAssetView(SVGAssetName.wave(tile.power)).frame(width: 20, height: 20)
                                        Text(tile.power.title)
                                    }
                                }
                                .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.coastalBlue)))
                                .help(tile.power.summary)
                            }
                        }
                        Spacer(minLength: 8)
                        Button("Skip") { viewModel.perform(.skipSpaceAction) }
                            .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: primary)))
                    }
                }
            }

        case .robustMerchantOverflowDiscard(let affected, _, _, _):
            let wares = WareType.allCases.filter { state.player(affected).wares.contains($0) }
            playerActionBanner(for: affected, fill: TwinTrailsTheme.vermilion.opacity(0.16)) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(state.configuration.name(for: affected)) lost Robust Merchant with 6 Wares — choose 1 Ware to return:")
                        .font(.headline)
                        .foregroundStyle(TwinTrailsTheme.vermilion)
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        ForEach(wares, id: \.self) { ware in
                            Button {
                                viewModel.perform(.discardOverflowWare(ware))
                            } label: {
                                HStack(spacing: 6) {
                                    SVGAssetView(SVGAssetName.ware(ware)).frame(width: 20, height: 20)
                                    Text(ware.displayName)
                                }
                            }
                            .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.vermilion)))
                        }
                        Spacer()
                    }
                }
            }

        case .mountainTownConfirm(let mtID, let drawCount):
            let town = state.topology.mountainTown(mtID)
            playerActionBanner(for: acting) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(name) · \(town.name)")
                        .font(.headline)
                        .foregroundStyle(primary)
                        .lineLimit(1)
                    Text("Draw \(drawCount) blind Ware\(drawCount == 1 ? "" : "s") from the cloth bag?")
                        .font(.subheadline)
                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                HStack(spacing: 8) {
                    Button("Skip") { viewModel.perform(.skipSpaceAction) }
                        .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: primary)))
                    Button("Draw \(drawCount) Wares") { viewModel.perform(.drawMountainWares) }
                        .buttonStyle(ActionTrayButtonStyle(role: .primary(background: primary)))
                }
            }

        case .mountainTownKeepWares(_, let drawn, let maxKeep):
            playerActionBanner(for: acting) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(name) · Drawn Wares — Select up to \(maxKeep) to keep (rest return to bag)")
                        .font(.headline)
                        .foregroundStyle(primary)
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        ForEach(Array(drawn.enumerated()), id: \.offset) { idx, ware in
                            let isSelected = selectedDrawnWareIndices.contains(idx)
                            Button {
                                if isSelected {
                                    selectedDrawnWareIndices.remove(idx)
                                } else if selectedDrawnWareIndices.count < maxKeep {
                                    selectedDrawnWareIndices.insert(idx)
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    SVGAssetView(SVGAssetName.ware(ware)).frame(width: 20, height: 20)
                                    Text(ware.displayName)
                                }
                            }
                            .buttonStyle(
                                ActionTrayButtonStyle(
                                    role: isSelected ? .primary(background: primary) : .secondary(tint: primary)
                                )
                            )
                        }
                        Spacer(minLength: 8)
                        Button("Confirm (\(selectedDrawnWareIndices.count) Kept)") {
                            viewModel.perform(.keepDrawnWares(indices: Array(selectedDrawnWareIndices).sorted()))
                        }
                        .buttonStyle(ActionTrayButtonStyle(role: .primary(background: primary)))
                    }
                }
            }

        case .coastalTownSellWares(_, let wareType, let pricePerWare, let maxQuantity):
            let clampedQty = max(1, min(selectedSellQuantity, maxQuantity))
            let totalCoins = clampedQty * pricePerWare
            playerActionBanner(for: acting) {
                SVGAssetView(SVGAssetName.ware(wareType)).frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(name) · Sell \(wareType.displayName)")
                        .font(.headline)
                        .foregroundStyle(primary)
                        .lineLimit(1)
                    Text("\(pricePerWare) coins each · select quantity to sell")
                        .font(.subheadline)
                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                        .lineLimit(1)
                }
                if maxQuantity > 1 {
                    Picker("Quantity", selection: $selectedSellQuantity) {
                        ForEach(1...maxQuantity, id: \.self) { q in
                            Text("\(q)").tag(q)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: CGFloat(maxQuantity) * 36)
                }
                Spacer(minLength: 8)
                HStack(spacing: 8) {
                    Button("Skip") { viewModel.perform(.skipSpaceAction) }
                        .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: primary)))
                    Button("Sell \(clampedQty) for \(totalCoins) Coins") {
                        viewModel.perform(.sellWares(quantity: clampedQty))
                    }
                    .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.vermilion)))
                }
            }

        case .artistActionChoice(_, let visitedPath, let paintFlipCount):
            let maxGifts = MovementCalculator.maxArtistGiftCount(for: acting, visitedPath: visitedPath, state: state)
            let subtitle: String = {
                if paintFlipCount > 0 && maxGifts > 0 {
                    return "Choose Paint or Gift, or skip this space."
                } else if paintFlipCount > 0 {
                    return "Paint to flip tiles face up, or skip."
                } else if maxGifts > 0 {
                    return "Gift a matching painting, or skip."
                }
                return "No Artist actions available on this space."
            }()

            if maxGifts <= 1 {
                playerActionBanner(for: acting) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(name) · Artist Action")
                            .font(.headline)
                            .foregroundStyle(primary)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(TwinTrailsTheme.sumiInk)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    HStack(spacing: 8) {
                        Button("Skip") { viewModel.perform(.skipSpaceAction) }
                            .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: primary)))
                        if paintFlipCount > 0 {
                            Button("Paint (Flip \(paintFlipCount) Tile\(paintFlipCount == 1 ? "" : "s"))") {
                                viewModel.perform(.artistPaint)
                            }
                            .buttonStyle(ActionTrayButtonStyle(role: .primary(background: primary)))
                        }
                        if maxGifts == 1 {
                            Button("Gift 1 Painting") {
                                viewModel.perform(.artistGift(count: 1))
                            }
                            .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.gold, foreground: TwinTrailsTheme.sumiInk)))
                        }
                    }
                }
            } else {
                playerActionBanner(for: acting) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(name) · Artist Action — Choose Paint OR Gift")
                            .font(.headline)
                            .foregroundStyle(primary)
                            .lineLimit(1)
                        HStack(spacing: 8) {
                            if paintFlipCount > 0 {
                                Button("Paint (Flip \(paintFlipCount) Tile\(paintFlipCount == 1 ? "" : "s"))") {
                                    viewModel.perform(.artistPaint)
                                }
                                .buttonStyle(ActionTrayButtonStyle(role: .primary(background: primary)))
                            }
                            ForEach(1...maxGifts, id: \.self) { count in
                                Button("Gift \(count) Painting\(count == 1 ? "" : "s")") {
                                    viewModel.perform(.artistGift(count: count))
                                }
                                .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.gold, foreground: TwinTrailsTheme.sumiInk)))
                            }
                            Spacer(minLength: 8)
                            Button("Skip") { viewModel.perform(.skipSpaceAction) }
                                .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: primary)))
                        }
                    }
                }
            }
        }
    }

    // MARK: - 3-Die Draft Tray

    private var diceTray: some View {
        let canPickDie: Bool = {
            if case .awaitingDieSelection = state.phase,
               viewModel.handoffPrompt == nil,
               viewModel.activeDiceRoll == nil {
                return true
            }
            return false
        }()
        let actorColor = state.currentActor.map { TwinTrailsTheme.primaryColor(for: $0) } ?? TwinTrailsTheme.subtleBorder

        return Group {
            if let activeRoll = viewModel.activeDiceRoll {
                // Fresh unpaused TimelineView mounted per roll guarantees smooth 60/120Hz animation on macOS
                TimelineView(.animation) { timeline in
                    diceRowContent(roll: activeRoll, now: timeline.date, canPickDie: canPickDie, actorColor: actorColor)
                }
                .id(activeRoll.id)
            } else {
                diceRowContent(roll: nil, now: Date(), canPickDie: canPickDie, actorColor: actorColor)
            }
        }
    }

    private func diceRowContent(roll: DiceRollAnimation?, now: Date, canPickDie: Bool, actorColor: Color) -> some View {
        HStack(spacing: 18) {
            Text("3-Die Draft")
                .font(.caption.bold())
                .foregroundStyle(TwinTrailsTheme.mutedInk)

            ForEach(Array(state.dice.enumerated()), id: \.element.id) { idx, die in
                let selectable = canPickDie && !die.isUsed
                let pose = computeDieRollPose(
                    roll: roll,
                    dieIndex: idx,
                    finalValue: die.value,
                    now: now
                )

                Button {
                    if selectable {
                        viewModel.perform(.selectDie(die.character))
                    }
                } label: {
                    VStack(spacing: 3) {
                        ZStack {
                            Ellipse()
                                .fill(Color.black.opacity(pose.shadowOpacity))
                                .frame(width: 44 * pose.shadowWidthScale, height: 10)
                                .blur(radius: pose.shadowBlur)
                                .offset(x: pose.offsetX, y: 26)

                            SVGAssetView(SVGAssetName.die(character: die.character, value: pose.displayValue))
                                .frame(width: 58, height: 58)
                                .scaleEffect(pose.scale)
                                .rotationEffect(.degrees(pose.spinDegrees))
                                .rotation3DEffect(
                                    .degrees(pose.tumble3DDegrees),
                                    axis: (x: idx == 1 ? 1.0 : 0.6, y: idx == 0 ? 1.0 : -0.7, z: 0.2)
                                )
                                .offset(x: pose.offsetX, y: -pose.bounceHeight)
                                .opacity(die.isUsed ? 0.34 : 1.0)

                            if die.isUsed && roll == nil {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(TwinTrailsTheme.mutedInk)
                            }
                        }
                        .frame(width: 66, height: 66)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(selectable ? actorColor : .clear, lineWidth: 2.5)
                        )
                        Text(die.character.displayName)
                            .font(.caption2.bold())
                            .foregroundStyle(die.isUsed ? TwinTrailsTheme.mutedInk : TwinTrailsTheme.sumiInk)
                    }
                }
                .buttonStyle(.plain)
                .disabled(!selectable)
            }

            Spacer()

            HStack(spacing: 6) {
                pickStepPill("1st", active: state.currentPickIndex == 0 && !isAwaitingRoll, owner: state.activePlayer)
                pickStepPill("2nd", active: state.currentPickIndex == 1 && !isAwaitingRoll, owner: state.activePlayer.opponent)
                pickStepPill("3rd", active: state.currentPickIndex == 2 && !isAwaitingRoll, owner: state.activePlayer)
            }
        }
    }

    private struct DieRollPose {
        let displayValue: Int
        let offsetX: CGFloat
        let bounceHeight: CGFloat
        let spinDegrees: Double
        let tumble3DDegrees: Double
        let scale: CGFloat
        let shadowOpacity: Double
        let shadowWidthScale: CGFloat
        let shadowBlur: CGFloat
    }

    private func computeDieRollPose(
        roll: DiceRollAnimation?,
        dieIndex: Int,
        finalValue: Int,
        now: Date
    ) -> DieRollPose {
        guard let roll else {
            return DieRollPose(
                displayValue: finalValue,
                offsetX: 0,
                bounceHeight: 0,
                spinDegrees: 0,
                tumble3DDegrees: 0,
                scale: 1.0,
                shadowOpacity: 0.22,
                shadowWidthScale: 1.0,
                shadowBlur: 2.0
            )
        }

        let phaseOffset = dieIndex < roll.phaseOffsets.count ? roll.phaseOffsets[dieIndex] : 0
        let activeSpan = max(0.25, roll.duration - phaseOffset)
        let elapsed = now.timeIntervalSince(roll.startTime) - phaseOffset

        if elapsed <= 0 {
            let throwX = dieIndex < roll.throwOffsets.count ? roll.throwOffsets[dieIndex] : 0
            return DieRollPose(
                displayValue: ((finalValue + dieIndex) % 3) + 1,
                offsetX: CGFloat(throwX),
                bounceHeight: 16,
                spinDegrees: -20,
                tumble3DDegrees: 25,
                scale: 1.06,
                shadowOpacity: 0.12,
                shadowWidthScale: 0.78,
                shadowBlur: 4.5
            )
        }

        let t = min(1.0, elapsed / activeSpan)
        if t >= 1.0 {
            return DieRollPose(
                displayValue: finalValue,
                offsetX: 0,
                bounceHeight: 0,
                spinDegrees: 0,
                tumble3DDegrees: 0,
                scale: 1.0,
                shadowOpacity: 0.22,
                shadowWidthScale: 1.0,
                shadowBlur: 2.0
            )
        }

        // Cubic ease-out for horizontal settle & spin deceleration
        let easeOut = 1.0 - pow(1.0 - t, 3.0)
        let throwX = (dieIndex < roll.throwOffsets.count ? roll.throwOffsets[dieIndex] : 0) * (1.0 - easeOut)
        let spinDir = dieIndex < roll.spinDirections.count ? roll.spinDirections[dieIndex] : 1.0

        // 3 damped tabletop bounces
        let decay = exp(-2.8 * t)
        let bounce = abs(sin(t * .pi * 3.0)) * decay
        let bounceHeight = CGFloat(bounce * 30.0)

        // Spin 360° smoothly to rest + 3D perspective tumble
        let spinDegrees = spinDir * (1.0 - easeOut) * 360.0
        let tumble3DDegrees = sin(t * .pi * 5.0) * (1.0 - t) * 52.0
        let scale = CGFloat(1.0 + bounce * 0.16)

        // Cycle faces rapidly during early bounces, lock onto true final face for final settle
        let displayValue: Int
        if t < 0.72 {
            let cycleTick = Int(t * 14.0) + dieIndex
            displayValue = (cycleTick % 3) + 1
        } else {
            displayValue = finalValue
        }

        return DieRollPose(
            displayValue: displayValue,
            offsetX: CGFloat(throwX),
            bounceHeight: bounceHeight,
            spinDegrees: spinDegrees,
            tumble3DDegrees: tumble3DDegrees,
            scale: scale,
            shadowOpacity: 0.22 - bounce * 0.12,
            shadowWidthScale: CGFloat(1.0 - bounce * 0.28),
            shadowBlur: CGFloat(2.0 + bounce * 4.5)
        )
    }

    private var isAwaitingRoll: Bool {
        if case .awaitingRoll = state.phase { return true }
        return false
    }

    private func pickStepPill(_ label: String, active: Bool, owner: PlayerColor) -> some View {
        let c = TwinTrailsTheme.primaryColor(for: owner)
        return Text("\(label) · \(owner.displayName.prefix(1))")
            .font(.caption2.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(active ? c : c.opacity(0.14), in: Capsule())
            .foregroundStyle(active ? .white : c)
    }
}

// MARK: - Unified Action Tray Button Style

private struct ActionTrayButtonStyle: ButtonStyle {
    enum Role {
        case primary(background: Color, foreground: Color = .white)
        case secondary(tint: Color)
    }

    let role: Role

    func makeBody(configuration: Configuration) -> some View {
        let backgroundColor: Color
        let foregroundColor: Color
        let borderColor: Color
        let borderWidth: CGFloat

        switch role {
        case .primary(let bg, let fg):
            backgroundColor = bg
            foregroundColor = fg
            borderColor = bg.opacity(0.25)
            borderWidth = 1
        case .secondary(let tint):
            backgroundColor = TwinTrailsTheme.cardSurface
            foregroundColor = TwinTrailsTheme.sumiInk
            borderColor = tint.opacity(0.42)
            borderWidth = 1.2
        }

        return configuration.label
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 12)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(borderColor, lineWidth: borderWidth)
            )
            .shadow(color: Color.black.opacity(configuration.isPressed ? 0.03 : 0.08), radius: 2, y: 1)
            .opacity(configuration.isPressed ? 0.82 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(RoundedRectangle(cornerRadius: 8))
    }
}
