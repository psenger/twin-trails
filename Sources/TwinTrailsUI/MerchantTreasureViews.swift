import SwiftUI
import TwinTrailsEngine

// MARK: - Irregular Overlapping Japanese Coin Pile

struct MerchantCoinPileView: View {
    let coins: Int
    let goldSlabs: Int
    let playerColor: PlayerColor

    @State private var gainGeneration: Int = 0
    @State private var animatedCoinStartIndex: Int = Int.max
    @State private var recentDelta: Int = 0
    @State private var showDeltaBadge: Bool = false
    @State private var forgeFlash: Bool = false
    @State private var coinTrayPulse: Bool = false

    private struct TreasureSnapshot: Equatable {
        let coins: Int
        let goldSlabs: Int
    }

    private struct CoinPlacement {
        let xFraction: CGFloat   // 0..1 across pile width
        let yOffset: CGFloat     // vertical organic scatter (-7..+7)
        let rotation: Double     // degrees
        let scale: CGFloat       // slight cast size variation
        let variantIndex: Int    // 0..5 across the 6 Japanese coin SVGs
    }

    // Two distinct hand-tuned irregular layouts so Purple and Green have unique organic coin heaps.
    // Deliberately non-uniform x spacing and clustered y scatter so coins overlap irregularly (some tightly stacked, some looser).
    private static let purplePlacements: [CoinPlacement] = [
        CoinPlacement(xFraction: 0.06, yOffset:  3.0, rotation: -16, scale: 1.00, variantIndex: 0),
        CoinPlacement(xFraction: 0.13, yOffset: -5.5, rotation:  22, scale: 0.96, variantIndex: 1),
        CoinPlacement(xFraction: 0.19, yOffset:  4.5, rotation:  -8, scale: 1.04, variantIndex: 2),
        CoinPlacement(xFraction: 0.32, yOffset: -1.5, rotation:  31, scale: 0.98, variantIndex: 3),
        CoinPlacement(xFraction: 0.38, yOffset: -6.5, rotation: -25, scale: 0.95, variantIndex: 4),
        CoinPlacement(xFraction: 0.45, yOffset:  5.5, rotation:  13, scale: 1.02, variantIndex: 5),
        CoinPlacement(xFraction: 0.56, yOffset:  1.0, rotation: -19, scale: 0.97, variantIndex: 1),
        CoinPlacement(xFraction: 0.63, yOffset: -6.0, rotation:  34, scale: 1.02, variantIndex: 0),
        CoinPlacement(xFraction: 0.74, yOffset:  4.0, rotation: -12, scale: 0.96, variantIndex: 3),
        CoinPlacement(xFraction: 0.81, yOffset: -2.0, rotation:  18, scale: 1.00, variantIndex: 2),
        CoinPlacement(xFraction: 0.90, yOffset:  3.5, rotation: -28, scale: 0.95, variantIndex: 5),
        CoinPlacement(xFraction: 0.50, yOffset: -1.0, rotation:   8, scale: 0.99, variantIndex: 4)
    ]

    private static let greenPlacements: [CoinPlacement] = [
        CoinPlacement(xFraction: 0.07, yOffset: -4.0, rotation:  17, scale: 0.98, variantIndex: 2),
        CoinPlacement(xFraction: 0.14, yOffset:  4.5, rotation: -21, scale: 1.03, variantIndex: 3),
        CoinPlacement(xFraction: 0.25, yOffset: -5.5, rotation:  14, scale: 0.95, variantIndex: 1),
        CoinPlacement(xFraction: 0.31, yOffset:  2.5, rotation: -27, scale: 1.01, variantIndex: 0),
        CoinPlacement(xFraction: 0.39, yOffset:  6.0, rotation:  24, scale: 0.97, variantIndex: 5),
        CoinPlacement(xFraction: 0.49, yOffset: -4.5, rotation: -10, scale: 1.03, variantIndex: 4),
        CoinPlacement(xFraction: 0.56, yOffset:  3.0, rotation:  29, scale: 0.96, variantIndex: 2),
        CoinPlacement(xFraction: 0.68, yOffset: -2.5, rotation: -18, scale: 1.01, variantIndex: 1),
        CoinPlacement(xFraction: 0.75, yOffset: -6.0, rotation:  11, scale: 0.98, variantIndex: 0),
        CoinPlacement(xFraction: 0.84, yOffset:  4.5, rotation: -14, scale: 0.96, variantIndex: 4),
        CoinPlacement(xFraction: 0.91, yOffset: -1.5, rotation:  23, scale: 0.95, variantIndex: 3),
        CoinPlacement(xFraction: 0.44, yOffset: -0.5, rotation: -31, scale: 0.99, variantIndex: 5)
    ]

    init(coins: Int, goldSlabs: Int, playerColor: PlayerColor) {
        self.coins = coins
        self.goldSlabs = goldSlabs
        self.playerColor = playerColor
    }

    private var placements: [CoinPlacement] {
        playerColor == .purple ? Self.purplePlacements : Self.greenPlacements
    }

    private var visibleCoinCount: Int {
        min(max(0, coins), placements.count)
    }

    var body: some View {
        HStack(spacing: 8) {
            // Irregular overlapping Japanese cash-coin pile
            GeometryReader { geo in
                let coinSize: CGFloat = 27
                let usableWidth = max(coinSize, geo.size.width - coinSize)
                let centerY = geo.size.height / 2

                ZStack {
                    if visibleCoinCount == 0 {
                        HStack(spacing: 5) {
                            SVGAssetView(.tokenCoinKanei1)
                                .frame(width: 19, height: 19)
                                .opacity(0.28)
                                .saturation(0.4)
                            Text("No coins yet")
                                .font(.caption2)
                                .foregroundStyle(TwinTrailsTheme.mutedInk.opacity(0.75))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 4)
                    } else {
                        ForEach(0..<visibleCoinCount, id: \.self) { idx in
                            let slot = placements[idx]
                            let xPos = (coinSize / 2) + slot.xFraction * usableWidth
                            let shouldAnimateDrop = idx >= animatedCoinStartIndex
                            let staggerIndex = max(0, idx - animatedCoinStartIndex)

                            AnimatedCashCoinView(
                                asset: SVGAssetName.coinVariant(for: slot.variantIndex),
                                targetRotation: slot.rotation,
                                targetScale: slot.scale,
                                shouldAnimateDrop: shouldAnimateDrop,
                                staggerDelay: Double(staggerIndex) * 0.048,
                                triggerGeneration: gainGeneration
                            )
                            .frame(width: coinSize, height: coinSize)
                            .position(x: xPos, y: centerY + slot.yOffset)
                            .zIndex(Double(idx))
                        }
                    }

                    // Warm golden sweep when coins forge into a Gold Bar
                    if forgeFlash {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        TwinTrailsTheme.gold.opacity(0.0),
                                        Color(red: 1.0, green: 0.90, blue: 0.48).opacity(0.55),
                                        TwinTrailsTheme.gold.opacity(0.0)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .transition(.opacity)
                    }
                }
            }
            .frame(height: 42)

            // Compact numeric coin readout + floating +N gain badge
            ZStack(alignment: .topTrailing) {
                VStack(alignment: .trailing, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(coins)")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(TwinTrailsTheme.sumiInk)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("/10")
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(TwinTrailsTheme.mutedInk)
                            .monospacedDigit()
                    }
                    Text(coins == 1 ? "coin" : "coins")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(TwinTrailsTheme.mutedInk)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(TwinTrailsTheme.cardSurface.opacity(0.82), in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(TwinTrailsTheme.gold.opacity(coinTrayPulse ? 0.9 : 0.35), lineWidth: coinTrayPulse ? 1.5 : 1)
                )

                if showDeltaBadge && recentDelta > 0 {
                    Text("+\(recentDelta)")
                        .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(
                            Capsule()
                                .fill(Color(red: 0.78, green: 0.52, blue: 0.08))
                        )
                        .shadow(color: Color.black.opacity(0.22), radius: 2, y: 1)
                        .offset(x: 4, y: -12)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.5).combined(with: .opacity).combined(with: .offset(y: 6)),
                            removal: .opacity.combined(with: .offset(y: -8))
                        ))
                }
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(TwinTrailsTheme.washiBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(TwinTrailsTheme.gold.opacity(coinTrayPulse ? 0.16 : 0.0))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(
                    forgeFlash ? Color(red: 0.92, green: 0.68, blue: 0.14) : TwinTrailsTheme.gold.opacity(coinTrayPulse ? 0.78 : 0.42),
                    lineWidth: (forgeFlash || coinTrayPulse) ? 1.6 : 1
                )
        )
        .help("Every 10 coins automatically forges into 1 Hand-Forged Gold Bar")
        .onChange(of: TreasureSnapshot(coins: coins, goldSlabs: goldSlabs)) { oldVal, newVal in
            handleTreasureChange(oldCoins: oldVal.coins, newCoins: newVal.coins, oldSlabs: oldVal.goldSlabs, newSlabs: newVal.goldSlabs)
        }
    }

    private func handleTreasureChange(oldCoins: Int, newCoins: Int, oldSlabs: Int, newSlabs: Int) {
        let oldWealth = oldSlabs * BoardTopology.coinsPerGoldSlab + oldCoins
        let newWealth = newSlabs * BoardTopology.coinsPerGoldSlab + newCoins
        let wealthDelta = newWealth - oldWealth

        guard wealthDelta > 0 else {
            animatedCoinStartIndex = Int.max
            return
        }

        let forgedSlab = newSlabs > oldSlabs
        if forgedSlab {
            // Coins wrapped around into a new gold bar; animate leftover coins dropping in after conversion
            animatedCoinStartIndex = 0
        } else {
            animatedCoinStartIndex = max(0, oldCoins)
        }
        gainGeneration &+= 1
        recentDelta = wealthDelta

        withAnimation(.spring(response: 0.28, dampingFraction: 0.65)) {
            showDeltaBadge = true
            coinTrayPulse = true
            if forgedSlab {
                forgeFlash = true
            }
        }

        let capturedGen = gainGeneration
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(380))
            guard capturedGen == gainGeneration else { return }
            withAnimation(.easeOut(duration: 0.35)) {
                coinTrayPulse = false
                forgeFlash = false
            }
            try? await Task.sleep(for: .milliseconds(620))
            guard capturedGen == gainGeneration else { return }
            withAnimation(.easeOut(duration: 0.32)) {
                showDeltaBadge = false
            }
        }
    }
}

private struct AnimatedCashCoinView: View {
    let asset: SVGAssetName
    let targetRotation: Double
    let targetScale: CGFloat
    let shouldAnimateDrop: Bool
    let staggerDelay: Double
    let triggerGeneration: Int

    @State private var dropOffsetY: CGFloat = 0
    @State private var spinOffset: Double = 0
    @State private var bounceScale: CGFloat = 1.0
    @State private var opacity: Double = 1.0
    @State private var glintOpacity: Double = 0.0
    @State private var glintScale: CGFloat = 0.7

    var body: some View {
        ZStack {
            // Brief metallic glint ring when a fresh coin lands
            Circle()
                .stroke(Color(red: 1.0, green: 0.91, blue: 0.56), lineWidth: 1.8)
                .scaleEffect(glintScale)
                .opacity(glintOpacity)

            SVGAssetView(asset)
                .shadow(color: Color.black.opacity(0.32), radius: 1.6, x: 0.7, y: 1.5)
        }
        .scaleEffect(targetScale * bounceScale)
        .rotationEffect(.degrees(targetRotation + spinOffset))
        .offset(y: dropOffsetY)
        .opacity(opacity)
        .onAppear {
            if shouldAnimateDrop && triggerGeneration > 0 {
                runDropAnimation()
            }
        }
        .onChange(of: triggerGeneration) { _, _ in
            if shouldAnimateDrop {
                runDropAnimation()
            }
        }
    }

    private func runDropAnimation() {
        dropOffsetY = -20
        spinOffset = -58
        bounceScale = 1.24
        opacity = 0.0
        glintOpacity = 0.0
        glintScale = 0.65

        withAnimation(.spring(response: 0.34, dampingFraction: 0.56).delay(staggerDelay)) {
            dropOffsetY = 0
            spinOffset = 0
            bounceScale = 1.0
            opacity = 1.0
        }

        Task { @MainActor in
            let delayMs = Int((staggerDelay + 0.10) * 1000)
            try? await Task.sleep(for: .milliseconds(delayMs))
            withAnimation(.easeOut(duration: 0.14)) {
                glintOpacity = 0.85
                glintScale = 1.22
            }
            try? await Task.sleep(for: .milliseconds(140))
            withAnimation(.easeOut(duration: 0.24)) {
                glintOpacity = 0.0
                glintScale = 1.48
            }
        }
    }
}

// MARK: - Hand-Forged Gold Bar Slots (6 Variations + Clang Animation)

struct MerchantGoldBarsRow: View {
    let goldSlabs: Int
    let playerColor: PlayerColor

    @State private var lastGoldSlabs: Int
    @State private var newlyForgedRange: Range<Int> = 0..<0
    @State private var forgeGeneration: Int = 0

    // Base 45° diagonal orientation with subtle handmade per-slot variation so forged bars feel hand-placed
    private static let purpleAngles: [Double] = [-47.5, -42.5, -46.0, -43.0, -47.0, -44.0]
    private static let greenAngles: [Double]  = [-43.0, -47.0, -44.0, -46.5, -42.5, -48.0]
    private static let purpleVariants: [Int]  = [0, 1, 2, 3, 4, 5]
    private static let greenVariants: [Int]   = [1, 4, 3, 0, 5, 2]

    init(goldSlabs: Int, playerColor: PlayerColor) {
        self.goldSlabs = goldSlabs
        self.playerColor = playerColor
        self._lastGoldSlabs = State(initialValue: goldSlabs)
    }

    var body: some View {
        let angles = playerColor == .purple ? Self.purpleAngles : Self.greenAngles
        let variants = playerColor == .purple ? Self.purpleVariants : Self.greenVariants

        HStack(spacing: 6) {
            ForEach(0..<BoardTopology.goldSlabPoints.count, id: \.self) { idx in
                let filled = idx < goldSlabs
                let pts = BoardTopology.goldSlabPoints[idx]
                let isNewlyForged = newlyForgedRange.contains(idx)
                let staggerIdx = max(0, idx - newlyForgedRange.lowerBound)

                VStack(spacing: 2) {
                    Text("\(pts)")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(filled ? TwinTrailsTheme.vermilion : TwinTrailsTheme.mutedInk)

                    RoundedRectangle(cornerRadius: 8)
                        .fill(TwinTrailsTheme.washiBackground)
                        .frame(height: 50)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(
                                    filled ? TwinTrailsTheme.gold.opacity(0.85) : TwinTrailsTheme.subtleBorder.opacity(0.85),
                                    style: filled
                                        ? StrokeStyle(lineWidth: 1.4)
                                        : StrokeStyle(lineWidth: 1.2, dash: [4, 2])
                                )
                        )
                        .overlay {
                            if !filled {
                                // Subtle etched 45° oval impression hinting at the Tenpo gold bar shape
                                Capsule()
                                    .stroke(TwinTrailsTheme.gold.opacity(0.32), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                                    .frame(width: 40, height: 21)
                                    .rotationEffect(.degrees(-45))
                            } else {
                                AnimatedGoldBarView(
                                    asset: SVGAssetName.goldBarVariant(for: variants[idx % variants.count]),
                                    targetAngle: angles[idx % angles.count],
                                    shouldAnimateClang: isNewlyForged,
                                    staggerDelay: Double(staggerIdx) * 0.16,
                                    triggerGeneration: forgeGeneration
                                )
                                .frame(width: 48, height: 28)
                            }
                        }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .onChange(of: goldSlabs) { oldValue, newValue in
            lastGoldSlabs = newValue
            if newValue > oldValue {
                newlyForgedRange = oldValue..<newValue
                forgeGeneration &+= 1
            } else {
                newlyForgedRange = 0..<0
            }
        }
    }
}

private struct AnimatedGoldBarView: View {
    let asset: SVGAssetName
    let targetAngle: Double
    let shouldAnimateClang: Bool
    let staggerDelay: Double
    let triggerGeneration: Int

    @State private var offsetY: CGFloat = 0
    @State private var scale: CGFloat = 1.0
    @State private var angleOffset: Double = 0
    @State private var sheenProgress: CGFloat = -1.2
    @State private var impactRingScale: CGFloat = 0.65
    @State private var impactRingOpacity: Double = 0.0

    var body: some View {
        ZStack {
            // Golden clang impact shockwave
            Capsule()
                .stroke(Color(red: 1.0, green: 0.87, blue: 0.38), lineWidth: 2.2)
                .scaleEffect(impactRingScale)
                .opacity(impactRingOpacity)

            SVGAssetView(asset)
                .overlay(
                    // Metallic diagonal sheen sweep across the newly forged bar
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [.clear, Color.white.opacity(0.75), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width * 0.45)
                        .rotationEffect(.degrees(20))
                        .offset(x: sheenProgress * geo.size.width)
                        .opacity(sheenProgress > -1.0 && sheenProgress < 1.5 ? 1 : 0)
                    }
                    .clipShape(Capsule())
                )
                .shadow(color: Color.black.opacity(0.32), radius: 2.0, x: 0.6, y: 1.8)
        }
        .scaleEffect(scale)
        .rotationEffect(.degrees(targetAngle + angleOffset))
        .offset(y: offsetY)
        .onAppear {
            if shouldAnimateClang && triggerGeneration > 0 {
                runClangAnimation()
            }
        }
        .onChange(of: triggerGeneration) { _, _ in
            if shouldAnimateClang {
                runClangAnimation()
            }
        }
    }

    private func runClangAnimation() {
        offsetY = -24
        scale = 1.38
        angleOffset = targetAngle >= 0 ? -12 : 12
        sheenProgress = -1.2
        impactRingScale = 0.72
        impactRingOpacity = 0.0

        // Heavy metallic slam into the slot with weighty recoil
        withAnimation(.spring(response: 0.30, dampingFraction: 0.52).delay(staggerDelay)) {
            offsetY = 0
            scale = 1.0
            angleOffset = 0
        }

        Task { @MainActor in
            let impactDelayMs = Int((staggerDelay + 0.11) * 1000)
            try? await Task.sleep(for: .milliseconds(impactDelayMs))

            withAnimation(.easeOut(duration: 0.18)) {
                impactRingOpacity = 0.92
                impactRingScale = 1.15
            }
            withAnimation(.easeInOut(duration: 0.44)) {
                sheenProgress = 1.45
            }
            try? await Task.sleep(for: .milliseconds(180))
            withAnimation(.easeOut(duration: 0.30)) {
                impactRingOpacity = 0.0
                impactRingScale = 1.42
            }
        }
    }
}
