import SwiftUI
import TwinTrailsEngine

public struct IslandBoardView: View {
    @Bindable var viewModel: GameSessionViewModel
    let state: GameState

    public init(viewModel: GameSessionViewModel, state: GameState) {
        self.viewModel = viewModel
        self.state = state
    }

    public var body: some View {
        GeometryReader { geo in
            let aspect = BoardTopology.referenceWidth / BoardTopology.referenceHeight
            let fitted = fittedRect(in: geo.size, aspect: aspect)

            ZStack(alignment: .topLeading) {
                // Static board + 8 landscape region emblems rasterized cleanly on GPU for 120fps animations
                let boardScale = fitted.width / 1200.0
                ZStack(alignment: .topLeading) {
                    SVGAssetView(.boardIsland)
                        .frame(width: fitted.width, height: fitted.height)
                        .clipShape(RoundedRectangle(cornerRadius: 20 * boardScale))
                        .shadow(color: Color(red: 0.16, green: 0.22, blue: 0.28).opacity(0.18), radius: 8, y: 3)

                    ForEach(state.topology.regions) { region in
                        let scale = fitted.width / 1200.0
                        let pos = point(region.center, in: fitted.size)
                        let emblemSize = 62 * scale
                        SVGAssetView(SVGAssetName.landscape(region.landscape))
                            .frame(width: emblemSize, height: emblemSize)
                            .clipShape(RoundedRectangle(cornerRadius: 10 * scale))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10 * scale)
                                    .stroke(Color(red: 0.48, green: 0.42, blue: 0.34).opacity(0.65), lineWidth: 2 * scale)
                            )
                            .shadow(color: .black.opacity(0.14), radius: 3 * scale, y: 1.5 * scale)
                            .opacity(0.86)
                            .position(pos)
                    }
                }
                .drawingGroup()
                .allowsHitTesting(false)

                // Station Icons on 16 Non-Town Coastal Spaces
                ForEach(state.topology.coastalNodes) { node in
                    stationIconOverlay(node: node, in: fitted.size)
                }

                // 4 Mountain Town Crisp Value Badges (dead-centered + corner rim pill so value stays readable under Merchants)
                ForEach(state.topology.mountainTowns) { town in
                    let scale = fitted.width / 1200.0
                    let pos = point(town.position, in: fitted.size)
                    let occupied = state.purple.merchantNodeID == .mountainTown(town.id) || state.green.merchantNodeID == .mountainTown(town.id)
                    ZStack(alignment: .bottomTrailing) {
                        Text("\(town.drawValue)")
                            .font(.system(size: max(14, 24 * scale), weight: .bold, design: .rounded))
                            .foregroundStyle(Color(red: 0.24, green: 0.19, blue: 0.15))
                            .opacity(occupied ? 0.25 : 1.0)
                            .frame(width: 56 * scale, height: 56 * scale)
                        if occupied {
                            Text("\(town.drawValue)")
                                .font(.system(size: max(10, 13 * scale), weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(width: 22 * scale, height: 22 * scale)
                                .background(Color(red: 0.29, green: 0.25, blue: 0.21), in: Circle())
                                .overlay(Circle().stroke(TwinTrailsTheme.vermilion, lineWidth: 1.5))
                                .offset(x: 6 * scale, y: 6 * scale)
                        }
                    }
                    .position(pos)
                    .help("\(town.name) — Draw \(town.drawValue) Wares")
                }

                // 8 Boutique Tokens on Coastal Towns
                ForEach(0..<min(8, state.boutiques.count), id: \.self) { townIndex in
                    let coastalID = state.topology.coastalNodeID(forCoastalTown: townIndex)
                    let pos = point(state.topology.coastalNode(coastalID).position, in: fitted.size)
                    boutiqueOverlay(token: state.boutiques[townIndex], scale: fitted.width / 1200.0)
                        .position(pos)
                }

                // 3 Wave Tile Ocean Slots (when enabled & on board)
                ForEach(state.waveTiles.filter { $0.owner == .board }, id: \.kind) { tile in
                    if let slotPt = state.topology.waveSlotPositions[tile.kind] {
                        let scale = fitted.width / 1200.0
                        SVGAssetView(SVGAssetName.wave(tile.power))
                            .frame(width: 84 * scale, height: 84 * scale)
                            .shadow(color: .black.opacity(0.18), radius: 3, y: 2)
                            .help("\(tile.power.title): \(tile.power.summary)")
                            .position(point(slotPt, in: fitted.size))
                    }
                }

                // Hover Path Preview Polyline
                hoverPathOverlay(in: fitted.size)

                // Legal Destination Highlights & Click Targets
                legalDestinationOverlay(in: fitted.size)

                // 6 Animated Character Meeples
                meeplesOverlay(in: fitted.size)
            }
            .frame(width: fitted.width, height: fitted.height)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }

    // MARK: - Overlays

    @ViewBuilder
    private func stationIconOverlay(node: CoastalNode, in size: CGSize) -> some View {
        let scale = size.width / 1200.0
        let pos = point(node.position, in: size)
        let iconSize = 36 * scale

        switch node.kind {
        case .temple:
            SVGAssetView(.iconTemple)
                .frame(width: iconSize, height: iconSize)
                .position(pos)
                .help(node.name + " (Temple)")
        case .garden:
            SVGAssetView(.iconGarden)
                .frame(width: iconSize, height: iconSize)
                .position(pos)
                .help(node.name + " (Garden)")
        case .seashore:
            SVGAssetView(.iconSeashore)
                .frame(width: iconSize, height: iconSize)
                .position(pos)
                .help(node.name + " (Seashore)")
        case .hotSpring:
            let onBoard = state.hotSpringOwner == .board
            SVGAssetView(.tokenHotSpring)
                .frame(width: (onBoard ? 52 : 36) * scale, height: (onBoard ? 52 : 36) * scale)
                .opacity(onBoard ? 1.0 : 0.42)
                .shadow(color: onBoard ? TwinTrailsTheme.vermilion.opacity(0.45) : .clear, radius: 5)
                .position(pos)
                .help(node.name + (onBoard ? " (Hot Spring Token Available)" : " (Hot Spring Held by Player)"))
        case .coastalTown:
            EmptyView()
        }
    }

    private func boutiqueOverlay(token: BoutiqueToken, scale: CGFloat) -> some View {
        ZStack(alignment: .bottomTrailing) {
            SVGAssetView(SVGAssetName.ware(token.ware))
                .frame(width: 54 * scale, height: 54 * scale)
            Text("\(token.value)")
                .font(.system(size: max(11, 13.5 * scale), weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 22 * scale, height: 22 * scale)
                .background(TwinTrailsTheme.vermilion, in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 1.5))
                .offset(x: 4 * scale, y: 4 * scale)
        }
        .help("\(token.ware.displayName) Boutique (\(token.value) coins)")
    }

    @ViewBuilder
    private func hoverPathOverlay(in size: CGSize) -> some View {
        let scale = size.width / 1200.0

        // Determine active preview curve (Pilgrim always visible when selected; Merchant/Artist on hover)
        let activeTrail: (pts: [CGPoint], ctrls: [CGPoint], color: Color, baseSteps: Int?)? = {
            if case .awaitingDestination(let actor, let die, _) = state.phase,
               viewModel.handoffPrompt == nil,
               die.character == .pilgrim {
                let move = MovementCalculator.pilgrimMove(for: actor, dieValue: die.value, in: state)
                let pts = move.path.map { point(state.topology.coastalNode($0).position, in: size) }
                let ctrls = (0..<max(0, move.path.count - 1)).map { idx in
                    point(BoardCurves.coastalControlPoint(from: move.path[idx]), in: size)
                }
                let baseSteps = MovementCalculator.effectivePilgrimSteps(for: actor, dieValue: die.value, in: state)
                return (pts, ctrls, TwinTrailsTheme.primaryColor(for: actor), baseSteps)
            }
            if viewModel.hoveredMerchantPath.count >= 2 {
                let pathIDs = viewModel.hoveredMerchantPath
                let pts = pathIDs.map { point(state.topology.position(of: $0), in: size) }
                let ctrls = (0..<(pathIDs.count - 1)).map { idx in
                    point(BoardCurves.orangeRoadControlPoint(from: pathIDs[idx], to: pathIDs[idx + 1], topology: state.topology), in: size)
                }
                let color = state.currentActor.map { TwinTrailsTheme.primaryColor(for: $0) } ?? TwinTrailsTheme.gold
                return (pts, ctrls, color, nil)
            }
            if viewModel.hoveredArtistPath.count >= 2 {
                let rawPts = viewModel.hoveredArtistPath.map { state.topology.region($0).center }
                let pts = rawPts.map { point($0, in: size) }
                let ctrls = (0..<(rawPts.count - 1)).map { idx in
                    point(BoardCurves.artistArcControlPoint(from: rawPts[idx], to: rawPts[idx + 1]), in: size)
                }
                let color = state.currentActor.map { TwinTrailsTheme.primaryColor(for: $0) } ?? TwinTrailsTheme.purplePrimary
                return (pts, ctrls, color, nil)
            }
            return nil
        }()

        if let trail = activeTrail, trail.pts.count >= 2 {
            TimelineView(.animation) { timeline in
                let elapsed = timeline.date.timeIntervalSinceReferenceDate
                let dashPhase = -CGFloat((elapsed * 44.0).truncatingRemainder(dividingBy: 36.0)) * scale

                ZStack {
                    Canvas { ctx, _ in
                        let path = curvedTrailPath(points: trail.pts, controls: trail.ctrls)

                        // White outer halo
                        ctx.stroke(
                            path,
                            with: .color(Color.white.opacity(0.92)),
                            style: StrokeStyle(lineWidth: 11 * scale, lineCap: .round, lineJoin: .round)
                        )

                        // Animated marching dashes flowing origin -> destination
                        ctx.stroke(
                            path,
                            with: .color(trail.color),
                            style: StrokeStyle(
                                lineWidth: 5.5 * scale,
                                lineCap: .round,
                                lineJoin: .round,
                                dash: [10 * scale, 8 * scale],
                                dashPhase: dashPhase
                            )
                        )
                    }
                    .frame(width: size.width, height: size.height)

                    // Numbered intermediate step markers (and skip badge if Pilgrim jumps an occupied space)
                    ForEach(1..<(trail.pts.count - 1), id: \.self) { stepIdx in
                        let isSkip = trail.baseSteps.map { stepIdx > $0 } ?? false
                        Text(isSkip ? "↷" : "\(stepIdx)")
                            .font(.system(size: max(9, 11 * scale), weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(width: 22 * scale, height: 22 * scale)
                            .background(isSkip ? TwinTrailsTheme.vermilion : trail.color, in: Circle())
                            .overlay(Circle().stroke(.white, lineWidth: 1.5))
                            .position(trail.pts[stepIdx])
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }

    private func curvedTrailPath(points: [CGPoint], controls: [CGPoint]) -> Path {
        Path { path in
            guard points.count >= 2 else { return }
            path.move(to: points[0])
            for i in 0..<(points.count - 1) {
                if i < controls.count {
                    path.addQuadCurve(to: points[i + 1], control: controls[i])
                } else {
                    path.addLine(to: points[i + 1])
                }
            }
        }
    }

    @ViewBuilder
    private func legalDestinationOverlay(in size: CGSize) -> some View {
        let scale = size.width / 1200.0
        if case .awaitingDestination(let actor, let die, _) = state.phase, viewModel.handoffPrompt == nil {
            let highlight = TwinTrailsTheme.primaryColor(for: actor)

            switch die.character {
            case .pilgrim:
                let move = MovementCalculator.pilgrimMove(for: actor, dieValue: die.value, in: state)
                let destPos = point(state.topology.coastalNode(move.destination).position, in: size)
                destinationTargetButton(diameter: 74 * scale, color: highlight) {
                    viewModel.perform(.movePilgrim(coastalNodeID: move.destination))
                } onHover: { hovering in
                    viewModel.hoveredCoastalPath = hovering ? move.path : []
                }
                .position(destPos)

            case .merchant:
                let paths = MovementCalculator.merchantPaths(for: actor, dieValue: die.value, in: state)
                let grouped = Dictionary(grouping: paths, by: { $0.last! })
                ForEach(Array(grouped.keys), id: \.id) { dest in
                    if let bestPath = grouped[dest]?.first {
                        let destPos = point(state.topology.position(of: dest), in: size)
                        destinationTargetButton(diameter: 82 * scale, color: highlight) {
                            viewModel.perform(.moveMerchant(path: bestPath))
                        } onHover: { hovering in
                            viewModel.hoveredMerchantPath = hovering ? bestPath : []
                        }
                        .position(destPos)
                    }
                }

            case .artist:
                let paths = MovementCalculator.artistPaths(for: actor, dieValue: die.value, in: state)
                let grouped = Dictionary(grouping: paths, by: { $0.last! })
                ForEach(Array(grouped.keys).sorted(), id: \.self) { regionID in
                    if let candidatePaths = grouped[regionID] {
                        // Pick path maximizing legal sequential gifts (important for Inspired Artist)
                        let bestPath = candidatePaths.max { a, b in
                            MovementCalculator.maxArtistGiftCount(for: actor, visitedPath: a, state: state)
                                < MovementCalculator.maxArtistGiftCount(for: actor, visitedPath: b, state: state)
                        } ?? candidatePaths[0]
                        let destPos = point(state.topology.region(regionID).center, in: size)
                        destinationTargetButton(diameter: 92 * scale, color: highlight) {
                            viewModel.perform(.moveArtist(path: bestPath))
                        } onHover: { hovering in
                            viewModel.hoveredArtistPath = hovering ? bestPath : []
                        }
                        .position(destPos)
                    }
                }
            }
        }
    }

    private func destinationTargetButton(
        diameter: CGFloat,
        color: Color,
        action: @escaping () -> Void,
        onHover: @escaping (Bool) -> Void
    ) -> some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.24))
                    .frame(width: diameter, height: diameter)
                Circle()
                    .stroke(color, lineWidth: 3)
                    .frame(width: diameter, height: diameter)
                Circle()
                    .stroke(.white, lineWidth: 1.5)
                    .frame(width: diameter - 5, height: diameter - 5)
            }
        }
        .buttonStyle(.plain)
        .onHover(perform: onHover)
    }

    private func meeplesOverlay(in size: CGSize) -> some View {
        let scale = size.width / 1200.0
        let meepleSize = 54 * scale
        let activeAnim = viewModel.activeMeepleAnimation

        let purplePilgrimPos = point(state.topology.coastalNode(state.purple.pilgrimNodeID).position, in: size)
        let greenPilgrimPos = point(state.topology.coastalNode(state.green.pilgrimNodeID).position, in: size)

        let sameMerchantTown = state.purple.merchantNodeID == state.green.merchantNodeID
        let merchantSpread = sameMerchantTown ? 20 * scale : 0
        let purpleMerchantBase = point(state.topology.position(of: state.purple.merchantNodeID), in: size)
        let greenMerchantBase = point(state.topology.position(of: state.green.merchantNodeID), in: size)

        let sameArtistRegion = state.purple.artistRegionID == state.green.artistRegionID
        let artistSpread = sameArtistRegion ? 24 * scale : 0
        let purpleArtistBase = point(state.topology.region(state.purple.artistRegionID).center, in: size)
        let greenArtistBase = point(state.topology.region(state.green.artistRegionID).center, in: size)

        // Centered directly over each landing spot (minimal lift so meeples look firmly planted on their node!)
        let restingPositions: [(PlayerColor, CharacterType, CGPoint)] = [
            (.purple, .pilgrim, CGPoint(x: purplePilgrimPos.x, y: purplePilgrimPos.y - 4 * scale)),
            (.green, .pilgrim, CGPoint(x: greenPilgrimPos.x, y: greenPilgrimPos.y - 4 * scale)),
            (.purple, .merchant, CGPoint(x: purpleMerchantBase.x - merchantSpread, y: purpleMerchantBase.y - 4 * scale)),
            (.green, .merchant, CGPoint(x: greenMerchantBase.x + merchantSpread, y: greenMerchantBase.y - 4 * scale)),
            (.purple, .artist, CGPoint(x: purpleArtistBase.x - artistSpread, y: purpleArtistBase.y - 2 * scale)),
            (.green, .artist, CGPoint(x: greenArtistBase.x + artistSpread, y: greenArtistBase.y - 2 * scale))
        ]

        return Group {
            if let activeAnim {
                // Fresh unpaused TimelineView mounted per animation guarantees 60/120Hz frames on macOS!
                TimelineView(.animation) { timeline in
                    meeplesLayer(
                        restingPositions: restingPositions,
                        activeAnim: activeAnim,
                        now: timeline.date,
                        meepleSize: meepleSize,
                        in: size,
                        scale: scale
                    )
                }
                .id(activeAnim.id)
            } else {
                meeplesLayer(
                    restingPositions: restingPositions,
                    activeAnim: nil,
                    now: Date(),
                    meepleSize: meepleSize,
                    in: size,
                    scale: scale
                )
            }
        }
        .allowsHitTesting(false)
    }

    private func meeplesLayer(
        restingPositions: [(PlayerColor, CharacterType, CGPoint)],
        activeAnim: MeepleHopAnimation?,
        now: Date,
        meepleSize: CGFloat,
        in size: CGSize,
        scale: CGFloat
    ) -> some View {
        ZStack {
            ForEach(Array(restingPositions.enumerated()), id: \.offset) { _, item in
                let (color, character, restingPos) = item
                let isAnimating = activeAnim?.color == color && activeAnim?.character == character
                let pose = isAnimating
                    ? computeHumanCarryPose(
                        animation: activeAnim!,
                        now: now,
                        restingEnd: restingPos,
                        in: size,
                        scale: scale
                    )
                    : MeeplePose(ground: restingPos, lift: 0, scaleFactor: 1.0, tiltDegrees: 0, shadowOpacity: 0.28, shadowRadius: 2.5 * scale)

                ZStack {
                    // Ground contact shadow stays on the board surface while piece is lifted in hand
                    Ellipse()
                        .fill(Color.black.opacity(pose.shadowOpacity))
                        .frame(
                            width: meepleSize * (0.58 - (pose.lift / max(1, 140 * scale)) * 0.20),
                            height: meepleSize * 0.20
                        )
                        .blur(radius: pose.shadowRadius)
                        .position(x: pose.ground.x, y: pose.ground.y + meepleSize * 0.42)

                    SVGAssetView(SVGAssetName.meeple(color: color, character: character))
                        .frame(width: meepleSize, height: meepleSize)
                        .scaleEffect(pose.scaleFactor)
                        .rotationEffect(.degrees(pose.tiltDegrees), anchor: .bottom)
                        .position(x: pose.ground.x, y: pose.ground.y - pose.lift)
                }
                .zIndex(isAnimating ? 10 : 1)
            }
        }
    }

    private struct MeeplePose {
        let ground: CGPoint
        let lift: CGFloat
        let scaleFactor: CGFloat
        let tiltDegrees: Double
        let shadowOpacity: Double
        let shadowRadius: CGFloat
    }

    /// Natural 3-phase human hand motion: Pick Up (0–18%) → Smooth Curved Carry (18–82%) → Tactile Set-Down (82–100%).
    private func computeHumanCarryPose(
        animation: MeepleHopAnimation,
        now: Date,
        restingEnd: CGPoint,
        in size: CGSize,
        scale: CGFloat
    ) -> MeeplePose {
        let segmentCount = max(1, animation.waypoints.count - 1)
        let elapsed = max(0, now.timeIntervalSince(animation.startTime))
        let total = max(0.25, animation.totalDuration)

        if elapsed >= total {
            return MeeplePose(ground: restingEnd, lift: 0, scaleFactor: 1.0, tiltDegrees: 0, shadowOpacity: 0.28, shadowRadius: 2.5 * scale)
        }

        let u = min(1.0, elapsed / total)
        let yBias: CGFloat = animation.character == .pilgrim ? -4 * scale : (animation.character == .merchant ? -4 * scale : -2 * scale)

        // 1. Unhurried travel progress along curved Bezier waypoints
        let carryStart = 0.14
        let carryEnd = 0.80
        let rawTravel = max(0.0, min(1.0, (u - carryStart) / (carryEnd - carryStart)))
        // Gentle blended ease so the piece never zips through the middle of the path
        let smoothstep = rawTravel * rawTravel * (3.0 - 2.0 * rawTravel)
        let travel = rawTravel * 0.45 + smoothstep * 0.55

        let scaled = travel * Double(segmentCount)
        let segIdx = min(segmentCount - 1, Int(scaled))
        let segT = CGFloat(max(0.0, min(1.0, scaled - Double(segIdx))))

        let rawStart = point(animation.waypoints[segIdx], in: size)
        let p0 = CGPoint(x: rawStart.x, y: rawStart.y + yBias)
        let p1: CGPoint
        if segIdx == segmentCount - 1 {
            p1 = restingEnd
        } else {
            let rawNext = point(animation.waypoints[segIdx + 1], in: size)
            p1 = CGPoint(x: rawNext.x, y: rawNext.y + yBias)
        }
        let ctrl: CGPoint
        if segIdx < animation.controlPoints.count {
            let rawCtrl = point(animation.controlPoints[segIdx], in: size)
            ctrl = CGPoint(x: rawCtrl.x, y: rawCtrl.y + yBias)
        } else {
            ctrl = CGPoint(x: (p0.x + p1.x) / 2, y: (p0.y + p1.y) / 2)
        }
        let groundPt = BoardCurves.evalQuad(p0: p0, ctrl: ctrl, p1: p1, t: segT)

        // 2. Vertical lift, hand sway wobble, drop, and damped wooden tabletop rock-to-settle
        let liftNorm: Double
        let scaleFactor: CGFloat
        let tilt: Double

        if u < 0.16 {
            // Deliberate pick-up off the starting space with playful finger tilt
            let p = u / 0.16
            let easeOut = 1.0 - pow(1.0 - p, 2.5)
            liftNorm = easeOut * 0.90
            scaleFactor = CGFloat(1.0 + easeOut * 0.28)
            tilt = -13.0 * easeOut
        } else if u < 0.78 {
            // Leisurely carry in hand with organic sway wobble & gentle bob
            let c = (u - 0.16) / (0.78 - 0.16)
            liftNorm = 0.90 + sin(c * .pi) * 0.18 + sin(c * .pi * 4.0) * 0.05
            scaleFactor = CGFloat(1.28 + sin(c * .pi) * 0.06)
            tilt = -13.0 * cos(c * .pi * 3.0)
        } else if u < 0.85 {
            // Decisive drop/set-down onto the destination space
            let d = (u - 0.78) / 0.07
            let easeIn = d * d
            liftNorm = 0.90 * (1.0 - easeIn)
            scaleFactor = CGFloat(1.28 - easeIn * 0.32)
            tilt = 11.0 * (1.0 - easeIn * 0.2)
        } else {
            // Real wooden tabletop wobble: rocks left-right-left around its bottom base before settling!
            let w = (u - 0.85) / 0.15
            let decay = exp(-3.2 * w)
            let miniBounce = abs(sin(w * .pi * 2.0)) * exp(-5.0 * w) * 0.14
            liftNorm = miniBounce
            scaleFactor = CGFloat(1.0 - sin(min(1.0, w * 3.0) * .pi) * 0.05 * decay)
            tilt = cos(w * .pi * 4.5) * decay * 15.0
        }

        let lift = CGFloat(liftNorm) * 52.0 * scale
        let shadowOpacity = max(0.08, 0.28 - liftNorm * 0.16)
        let shadowRadius = CGFloat(2.5 + liftNorm * 7.0) * scale

        return MeeplePose(
            ground: groundPt,
            lift: lift,
            scaleFactor: scaleFactor,
            tiltDegrees: tilt,
            shadowOpacity: shadowOpacity,
            shadowRadius: shadowRadius
        )
    }

    // MARK: - Geometry Helpers

    private func fittedRect(in container: CGSize, aspect: Double) -> CGRect {
        guard container.width > 0, container.height > 0 else { return .zero }
        let containerAspect = container.width / container.height
        let width: CGFloat
        let height: CGFloat
        if containerAspect > aspect {
            height = container.height
            width = height * aspect
        } else {
            width = container.width
            height = width / aspect
        }
        return CGRect(x: 0, y: 0, width: width, height: height)
    }

    private func point(_ bp: BoardPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: bp.x * size.width, y: bp.y * size.height)
    }
}
