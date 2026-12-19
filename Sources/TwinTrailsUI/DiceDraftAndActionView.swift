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

    private let actionBannerHeight: CGFloat = 124

    public var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topLeading) {
                if let handoff = viewModel.handoffPrompt {
                    handoffBanner(handoff)
                } else if viewModel.isCurrentActorAI, let actor = state.currentActor {
                    aiActingBanner(actor: actor)
                } else {
                    contextualActionPanel
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: actionBannerHeight, maxHeight: actionBannerHeight, alignment: .topLeading)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Turn action panel")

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
        return HStack(alignment: .top, spacing: 12) {
            SVGAssetView(SVGAssetName.playerAvatar(for: handoff.nextPlayer, avatar: state.configuration.avatar(for: handoff.nextPlayer)))
                .frame(width: 40, height: 40)
                .shadow(color: Color.black.opacity(0.18), radius: 2, y: 1)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 8) {
                Text("\(handoff.title) · \(handoff.subtitle)")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                    .frame(height: 20, alignment: .leading)
                ActionButtonFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                    Button("I'm Ready") {
                        viewModel.dismissHandoff()
                    }
                    .buttonStyle(ActionTrayButtonStyle(role: .primary(background: .white, foreground: primary)))
                    .keyboardShortcut(.return, modifiers: [])
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: actionBannerHeight, maxHeight: actionBannerHeight, alignment: .topLeading)
        .background(primary, in: RoundedRectangle(cornerRadius: 12))
    }

    /// Shared fixed-height container matching the active Player Header Card's border color, 2.5pt thickness, shadow, and player avatar.
    /// Top-aligned geometry guarantees zero vertical layout shift across all game phases.
    private func playerActionBanner<Content: View>(
        for color: PlayerColor,
        fill: Color? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let primary = TwinTrailsTheme.primaryColor(for: color)
        return HStack(alignment: .top, spacing: 12) {
            SVGAssetView(SVGAssetName.playerAvatar(for: color, avatar: state.configuration.avatar(for: color)))
                .frame(width: 40, height: 40)
                .shadow(color: Color.black.opacity(0.12), radius: 2, y: 1)
                .padding(.top, 2)
            content()
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: actionBannerHeight, maxHeight: actionBannerHeight, alignment: .topLeading)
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

    private func bannerHeader(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.headline)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .frame(height: 20, alignment: .leading)
    }

    // MARK: - AI Acting Status Banner

    private func aiActingBanner(actor: PlayerColor) -> some View {
        let primary = TwinTrailsTheme.primaryColor(for: actor)
        let name = state.configuration.name(for: actor)
        let difficulty = state.configuration.aiDifficulty(for: actor)
        let phaseDetail: String = {
            switch state.phase {
            case .awaitingRoll:
                return "Turn \(state.turnNumber) — Rolling all 3 character dice…"
            case .awaitingDieSelection(_, let pickIndex):
                let pickName = pickIndex == 0 ? "1st Pick" : (pickIndex == 1 ? "2nd Pick" : "3rd Pick")
                return "\(pickName) — Choosing an available character die…"
            case .awaitingDestination(_, let die, let isHotSpring):
                return isHotSpring
                    ? "Hot Spring repeat — Moving \(die.character.displayName)…"
                    : "Moving \(die.character.displayName) across the island…"
            case .awaitingSpaceAction(_, .robustMerchantOverflowDiscard, _, _):
                return "Choosing an overflow Ware to return to the bag…"
            case .awaitingSpaceAction(_, _, let die, _):
                return "Resolving \(die.character.displayName) space action…"
            case .awaitingHotSpringDecision(_, let lastDie):
                return "Deciding whether to spend Hot Spring on \(lastDie.character.displayName)…"
            case .gameOver:
                return "Journey complete."
            }
        }()

        return playerActionBanner(for: actor) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    bannerHeader("\(name) (\(difficulty.displayName)) is thinking…", color: primary)
                    ProgressView()
                        .controlSize(.small)
                }
                HStack(spacing: 8) {
                    Text(phaseDetail)
                        .font(.subheadline)
                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("AI · \(difficulty.skillLabel)")
                        .font(.caption2.bold())
                        .foregroundStyle(primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(primary.opacity(0.14), in: Capsule())
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), \(difficulty.displayName) AI, is acting. \(phaseDetail)")
    }

    // MARK: - Contextual Action Drawer

    @ViewBuilder
    private var contextualActionPanel: some View {
        switch state.phase {
        case .awaitingRoll(let active):
            let name = state.configuration.name(for: active)
            playerActionBanner(for: active) {
                VStack(alignment: .leading, spacing: 8) {
                    bannerHeader("\(name)'s Turn \(state.turnNumber) — Roll all 3 character dice", color: TwinTrailsTheme.primaryColor(for: active))
                    ActionButtonFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        Button {
                            viewModel.perform(.rollDice)
                        } label: {
                            Label("Roll 3 Dice", systemImage: "dice.fill")
                        }
                        .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.primaryColor(for: active))))
                        .keyboardShortcut(.space, modifiers: [])
                    }
                }
            }

        case .awaitingDieSelection(let acting, let pickIndex):
            let name = state.configuration.name(for: acting)
            let pickName = pickIndex == 0 ? "1st Pick" : (pickIndex == 1 ? "2nd Pick (Opponent)" : "3rd Pick (Final Die)")
            playerActionBanner(for: acting) {
                VStack(alignment: .leading, spacing: 8) {
                    bannerHeader("\(name) · \(pickName)", color: TwinTrailsTheme.primaryColor(for: acting))
                    Text("Choose an available character die below.")
                        .font(.subheadline)
                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                        .lineLimit(2)
                }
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
                VStack(alignment: .leading, spacing: 8) {
                    bannerHeader("\(name) · Move \(die.character.displayName)\(repeatBadge)", color: TwinTrailsTheme.primaryColor(for: acting))
                    Text("Click a highlighted destination on the island (\(stepsText)).")
                        .font(.subheadline)
                        .foregroundStyle(TwinTrailsTheme.sumiInk)
                        .lineLimit(2)
                }
            }

        case .awaitingSpaceAction(let acting, let pending, _, _):
            spaceActionCard(acting: acting, pending: pending)

        case .awaitingHotSpringDecision(let acting, let lastDie):
            let name = state.configuration.name(for: acting)
            playerActionBanner(for: acting, fill: TwinTrailsTheme.vermilion.opacity(0.14)) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        SVGAssetView(.tokenHotSpring).frame(width: 18, height: 18)
                        bannerHeader("\(name) · Hot Spring — Repeat \(lastDie.character.displayName) (\(lastDie.value))?", color: TwinTrailsTheme.vermilion)
                    }
                    ActionButtonFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        Button("Spend Hot Spring") {
                            viewModel.perform(.spendHotSpring)
                        }
                        .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.vermilion)))
                        Button("Save for Later") {
                            viewModel.perform(.declineHotSpring)
                        }
                        .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: TwinTrailsTheme.vermilion)))
                    }
                }
            }

        case .gameOver:
            HStack(alignment: .top) {
                Text("Journey complete — see final scoring summary.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(TwinTrailsTheme.mutedInk)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: actionBannerHeight, maxHeight: actionBannerHeight, alignment: .topLeading)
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
                VStack(alignment: .leading, spacing: 8) {
                    bannerHeader("\(name) · \(node.name)", color: primary)
                    ActionButtonFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        Button(actionTitle) { viewModel.perform(.resolvePilgrimSpace) }
                            .buttonStyle(ActionTrayButtonStyle(role: .primary(background: primary)))
                        Button("Skip") { viewModel.perform(.skipSpaceAction) }
                            .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: primary)))
                    }
                }
            }

        case .seashoreWaveChoice(let availableKinds):
            let stealing = state.waveTiles.allSatisfy { $0.owner != .board }
            playerActionBanner(for: acting) {
                VStack(alignment: .leading, spacing: 8) {
                    bannerHeader("\(name) · Seashore — \(stealing ? "Steal a Wave tile" : "Claim an unclaimed Wave tile")", color: primary)
                    ActionButtonFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        ForEach(availableKinds, id: \.self) { kind in
                            if let tile = state.waveTiles.first(where: { $0.kind == kind }) {
                                Button {
                                    viewModel.perform(.claimOrStealWaveTile(kind))
                                } label: {
                                    HStack(spacing: 5) {
                                        SVGAssetView(SVGAssetName.wave(tile.power)).frame(width: 18, height: 18)
                                        Text(tile.power.title)
                                    }
                                }
                                .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.coastalBlue)))
                                .help(tile.power.summary)
                            }
                        }
                        Button("Skip") { viewModel.perform(.skipSpaceAction) }
                            .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: primary)))
                    }
                }
            }

        case .robustMerchantOverflowDiscard(let affected, _, _, _):
            let wares = WareType.allCases.filter { state.player(affected).wares.contains($0) }
            playerActionBanner(for: affected, fill: TwinTrailsTheme.vermilion.opacity(0.16)) {
                VStack(alignment: .leading, spacing: 8) {
                    bannerHeader("\(state.configuration.name(for: affected)) lost Robust Merchant (6 Wares) — return 1:", color: TwinTrailsTheme.vermilion)
                    ActionButtonFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        ForEach(wares, id: \.self) { ware in
                            Button {
                                viewModel.perform(.discardOverflowWare(ware))
                            } label: {
                                HStack(spacing: 5) {
                                    SVGAssetView(SVGAssetName.ware(ware)).frame(width: 18, height: 18)
                                    Text(ware.displayName)
                                }
                            }
                            .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.vermilion)))
                        }
                    }
                }
            }

        case .mountainTownConfirm(let mtID, let drawCount):
            let town = state.topology.mountainTown(mtID)
            playerActionBanner(for: acting) {
                VStack(alignment: .leading, spacing: 8) {
                    bannerHeader("\(name) · \(town.name) — Draw \(drawCount) blind Ware\(drawCount == 1 ? "" : "s")?", color: primary)
                    ActionButtonFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        Button("Draw \(drawCount) Wares") { viewModel.perform(.drawMountainWares) }
                            .buttonStyle(ActionTrayButtonStyle(role: .primary(background: primary)))
                        Button("Skip") { viewModel.perform(.skipSpaceAction) }
                            .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: primary)))
                    }
                }
            }

        case .mountainTownKeepWares(_, let drawn, let maxKeep):
            let sortedDrawn = drawn.enumerated().sorted {
                if $0.element != $1.element { return $0.element < $1.element }
                return $0.offset < $1.offset
            }
            playerActionBanner(for: acting) {
                VStack(alignment: .leading, spacing: 8) {
                    bannerHeader("\(name) · Drawn Wares — Select up to \(maxKeep) to keep", color: primary)
                    ActionButtonFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        ForEach(sortedDrawn, id: \.offset) { idx, ware in
                            let isSelected = selectedDrawnWareIndices.contains(idx)
                            Button {
                                if isSelected {
                                    selectedDrawnWareIndices.remove(idx)
                                } else if selectedDrawnWareIndices.count < maxKeep {
                                    selectedDrawnWareIndices.insert(idx)
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    SVGAssetView(SVGAssetName.ware(ware)).frame(width: 18, height: 18)
                                    Text(ware.displayName)
                                }
                            }
                            .buttonStyle(
                                ActionTrayButtonStyle(
                                    role: isSelected ? .primary(background: primary) : .secondary(tint: primary)
                                )
                            )
                        }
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
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        SVGAssetView(SVGAssetName.ware(wareType)).frame(width: 18, height: 18)
                        bannerHeader("\(name) · Sell \(wareType.displayName) (\(pricePerWare) coins each)", color: primary)
                    }
                    ActionButtonFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        if maxQuantity > 1 {
                            Picker("Quantity", selection: $selectedSellQuantity) {
                                ForEach(1...maxQuantity, id: \.self) { q in
                                    Text("\(q)").tag(q)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: min(CGFloat(maxQuantity) * 32, 192), height: 34)
                        }
                        Button("Sell \(clampedQty) for \(totalCoins) Coins") {
                            viewModel.perform(.sellWares(quantity: clampedQty))
                        }
                        .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.vermilion)))
                        Button("Skip") { viewModel.perform(.skipSpaceAction) }
                            .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: primary)))
                    }
                }
            }

        case .artistActionChoice(_, let visitedPath, let paintFlipCount):
            let maxGifts = MovementCalculator.maxArtistGiftCount(for: acting, visitedPath: visitedPath, state: state)
            let headerDetail: String = {
                if paintFlipCount > 0 && maxGifts > 0 {
                    return "Choose Paint or Gift"
                } else if paintFlipCount > 0 {
                    return "Paint or skip"
                } else if maxGifts > 0 {
                    return "Gift or skip"
                }
                return "No actions available"
            }()

            playerActionBanner(for: acting) {
                VStack(alignment: .leading, spacing: 8) {
                    bannerHeader("\(name) · Artist Action — \(headerDetail)", color: primary)
                    ActionButtonFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        if paintFlipCount > 0 {
                            Button("Paint (Flip \(paintFlipCount) Tile\(paintFlipCount == 1 ? "" : "s"))") {
                                viewModel.perform(.artistPaint)
                            }
                            .buttonStyle(ActionTrayButtonStyle(role: .primary(background: primary)))
                        }
                        if maxGifts > 0 {
                            ForEach(1...maxGifts, id: \.self) { count in
                                let label = maxGifts > 1 ? "Gift \(count)" : "Gift 1 Painting"
                                Button(label) {
                                    viewModel.perform(.artistGift(count: count))
                                }
                                .buttonStyle(ActionTrayButtonStyle(role: .primary(background: TwinTrailsTheme.gold, foreground: TwinTrailsTheme.sumiInk)))
                            }
                        }
                        Button("Skip") { viewModel.perform(.skipSpaceAction) }
                            .buttonStyle(ActionTrayButtonStyle(role: .secondary(tint: primary)))
                    }
                }
            }
        }
    }

    // MARK: - 3-Die Draft Tray

    private var diceTray: some View {
        let canPickDie: Bool = {
            if case .awaitingDieSelection = state.phase,
               !viewModel.isCurrentActorAI,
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
        HStack(spacing: 10) {
            Text("3-Die Draft")
                .font(.caption.bold())
                .foregroundStyle(TwinTrailsTheme.mutedInk)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)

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
                .accessibilityLabel("\(die.character.displayName) die, \(die.value) step\(die.value == 1 ? "" : "s"), \(die.isUsed ? "used" : (selectable ? "available" : "unavailable"))")
            }

            Spacer(minLength: 6)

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
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .frame(width: 50, height: 22)
            .background(active ? c : c.opacity(0.14), in: Capsule())
            .foregroundStyle(active ? .white : c)
            .accessibilityLabel("\(label) pick, \(owner.displayName)\(active ? ", active" : "")")
    }
}

// MARK: - Wrapping Action Button Flow Layout

/// Wraps action buttons onto additional rows when the center column narrows,
/// preventing wide button rows from expanding the center column and clipping the side panels.
private struct ActionButtonFlowLayout: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let availableWidth = proposal.width ?? .infinity

        var rows: [[CGSize]] = [[]]
        var currentRowWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].isEmpty ? size.width : horizontalSpacing + size.width
            if !rows[rows.count - 1].isEmpty && currentRowWidth + needed > availableWidth {
                rows.append([size])
                currentRowWidth = size.width
            } else {
                rows[rows.count - 1].append(size)
                currentRowWidth += needed
            }
        }

        var maxRowWidth: CGFloat = 0
        var totalHeight: CGFloat = 0
        for (idx, row) in rows.enumerated() {
            let rowWidth = row.reduce(0) { $0 + $1.width } + CGFloat(max(0, row.count - 1)) * horizontalSpacing
            let rowHeight = row.map(\.height).max() ?? 0
            maxRowWidth = max(maxRowWidth, rowWidth)
            totalHeight += rowHeight
            if idx > 0 {
                totalHeight += verticalSpacing
            }
        }

        let resolvedWidth = proposal.width.map { min($0, maxRowWidth) } ?? maxRowWidth
        return CGSize(width: max(0, resolvedWidth), height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let maxX = bounds.maxX
        var cursorX = bounds.minX
        var cursorY = bounds.minY
        var currentRowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if cursorX > bounds.minX && cursorX + size.width > maxX {
                cursorX = bounds.minX
                cursorY += currentRowHeight + verticalSpacing
                currentRowHeight = 0
            }
            subview.place(
                at: CGPoint(x: cursorX, y: cursorY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            cursorX += size.width + horizontalSpacing
            currentRowHeight = max(currentRowHeight, size.height)
        }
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
            .padding(.horizontal, 10)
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
