import SwiftUI
import TwinTrailsEngine

/// Crisp GPU-cached traditional Japanese Seigaiha (青海波) interlocking concentric wave pattern.
public struct SeigaihaPatternCanvas: View {
    let radius: CGFloat
    let topColor: Color
    let bottomColor: Color
    let strokeColor: Color
    let highlightColor: Color
    let strokeOpacity: Double
    let highlightOpacity: Double

    public init(
        radius: CGFloat = 26,
        topColor: Color,
        bottomColor: Color,
        strokeColor: Color,
        highlightColor: Color = .white,
        strokeOpacity: Double = 0.16,
        highlightOpacity: Double = 0.20
    ) {
        self.radius = radius
        self.topColor = topColor
        self.bottomColor = bottomColor
        self.strokeColor = strokeColor
        self.highlightColor = highlightColor
        self.strokeOpacity = strokeOpacity
        self.highlightOpacity = highlightOpacity
    }

    public var body: some View {
        Canvas { ctx, size in
            guard size.width > 0, size.height > 0 else { return }

            // Clip strictly to bounds so edge Seigaiha arcs never bleed over toolbars or adjacent panels
            let bgRect = CGRect(origin: .zero, size: size)
            ctx.clip(to: Path(bgRect))

            // Base vertical parchment gradient
            ctx.fill(
                Path(bgRect),
                with: .linearGradient(
                    Gradient(colors: [topColor, bottomColor]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )

            // Pre-extract RGBA components for seamless row-matched scale fills
            let topComp = rgbaComponents(topColor)
            let botComp = rgbaComponents(bottomColor)

            let r = radius
            let dx = r * 2.0
            let dy = r * 0.50

            let rings: [(CGFloat, Bool, CGFloat, Double)] = [
                (1.00, false, 1.15, strokeOpacity),
                (0.75, false, 0.95, strokeOpacity * 0.85),
                (0.50, true,  0.90, highlightOpacity),
                (0.25, false, 0.90, strokeOpacity * 0.78),
            ]

            var row = 0
            var y: CGFloat = 0
            while y <= size.height + r {
                let t = max(0, min(1, y / max(1, size.height)))
                let fillColor = Color(
                    red: topComp.r + (botComp.r - topComp.r) * t,
                    green: topComp.g + (botComp.g - topComp.g) * t,
                    blue: topComp.b + (botComp.b - topComp.b) * t
                )
                let offset: CGFloat = (row % 2 == 1) ? r : 0
                var x: CGFloat = -r + offset
                while x <= size.width + r {
                    let outerRect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                    let outerPath = Path(ellipseIn: outerRect)
                    ctx.fill(outerPath, with: .color(fillColor))

                    for (factor, isHighlight, lineWidth, opacity) in rings {
                        let rr = r * factor
                        let ringRect = CGRect(x: x - rr, y: y - rr, width: rr * 2, height: rr * 2)
                        ctx.stroke(
                            Path(ellipseIn: ringRect),
                            with: .color((isHighlight ? highlightColor : strokeColor).opacity(opacity)),
                            lineWidth: lineWidth
                        )
                    }
                    x += dx
                }
                y += dy
                row += 1
            }
        }
        .clipped()
        .drawingGroup()
        .allowsHitTesting(false)
    }

    private func rgbaComponents(_ color: Color) -> (r: Double, g: Double, b: Double) {
        let nsColor = NSColor(color).usingColorSpace(.sRGB) ?? NSColor(red: 0.96, green: 0.94, blue: 0.90, alpha: 1)
        return (Double(nsColor.redComponent), Double(nsColor.greenComponent), Double(nsColor.blueComponent))
    }
}

/// Traditional Japanese woodblock backdrop for each player's sidebar:
/// subtle player-tinted Seigaiha scales + a quiet bottom ukiyo-e wave, kumo cloud, and concentric sun vignette.
public struct PlayerPanelBackdropView: View {
    let color: PlayerColor

    public init(color: PlayerColor) {
        self.color = color
    }

    public var body: some View {
        let isPurple = color == .purple
        let topTone = isPurple
            ? Color(red: 0.962, green: 0.945, blue: 0.958)
            : Color(red: 0.945, green: 0.960, blue: 0.948)
        let bottomTone = isPurple
            ? Color(red: 0.918, green: 0.892, blue: 0.935)
            : Color(red: 0.888, green: 0.928, blue: 0.904)
        let ringTone = isPurple
            ? Color(red: 0.34, green: 0.24, blue: 0.48)
            : Color(red: 0.16, green: 0.36, blue: 0.28)
        let waveTone = isPurple
            ? Color(red: 0.22, green: 0.25, blue: 0.44)
            : Color(red: 0.15, green: 0.33, blue: 0.36)
        let sunTone = Color(red: 0.78, green: 0.38, blue: 0.25)

        ZStack {
            SeigaihaPatternCanvas(
                radius: 26,
                topColor: topTone,
                bottomColor: bottomTone,
                strokeColor: ringTone,
                highlightColor: Color(red: 0.99, green: 0.97, blue: 0.93),
                strokeOpacity: 0.16,
                highlightOpacity: 0.36
            )

            // Bottom woodblock vignette: concentric terracotta sun, drifting kumo cloud, & curling ukiyo-e wave
            Canvas { ctx, size in
                guard size.width > 60, size.height > 120 else { return }

                // Mirror horizontally for Green (right side) so both panels sweep gracefully inward toward the island
                if !isPurple {
                    ctx.translateBy(x: size.width, y: 0)
                    ctx.scaleBy(x: -1, y: 1)
                }

                let w = size.width
                let h = size.height

                // 1. Subtle Concentric Woodblock Sun resting low near the inner corner
                let sunCenter = CGPoint(x: w * 0.74, y: h - 108)
                let sunRadius: CGFloat = 62
                ctx.fill(
                    Path(ellipseIn: CGRect(x: sunCenter.x - sunRadius, y: sunCenter.y - sunRadius, width: sunRadius * 2, height: sunRadius * 2)),
                    with: .color(sunTone.opacity(0.16))
                )
                for frac in [0.80, 0.60, 0.40, 0.20] as [CGFloat] {
                    let rr = sunRadius * frac
                    ctx.stroke(
                        Path(ellipseIn: CGRect(x: sunCenter.x - rr, y: sunCenter.y - rr, width: rr * 2, height: rr * 2)),
                        with: .color(Color(red: 0.98, green: 0.95, blue: 0.89).opacity(0.45)),
                        lineWidth: 1.2
                    )
                }

                // 2. Traditional Swirling Kumo (Cloud) Ribbon floating gently above the sun
                var kumo = Path()
                let ky = h - 166
                kumo.move(to: CGPoint(x: w * 0.12, y: ky))
                kumo.addLine(to: CGPoint(x: w * 0.48, y: ky))
                kumo.addCurve(
                    to: CGPoint(x: w * 0.48, y: ky + 13),
                    control1: CGPoint(x: w * 0.56, y: ky),
                    control2: CGPoint(x: w * 0.56, y: ky + 13)
                )
                kumo.addLine(to: CGPoint(x: w * 0.28, y: ky + 13))
                kumo.addCurve(
                    to: CGPoint(x: w * 0.28, y: ky + 26),
                    control1: CGPoint(x: w * 0.20, y: ky + 13),
                    control2: CGPoint(x: w * 0.20, y: ky + 26)
                )
                kumo.addLine(to: CGPoint(x: w * 0.58, y: ky + 26))
                ctx.stroke(
                    kumo,
                    with: .color(waveTone.opacity(0.22)),
                    style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)
                )

                // 3. Distant Ukiyo-e Mountain / Swell Band
                var backWave = Path()
                backWave.move(to: CGPoint(x: -10, y: h))
                backWave.addLine(to: CGPoint(x: -10, y: h - 54))
                backWave.addQuadCurve(to: CGPoint(x: w * 0.38, y: h - 76), control: CGPoint(x: w * 0.16, y: h - 88))
                backWave.addQuadCurve(to: CGPoint(x: w * 0.78, y: h - 46), control: CGPoint(x: w * 0.58, y: h - 62))
                backWave.addQuadCurve(to: CGPoint(x: w + 10, y: h - 62), control: CGPoint(x: w * 0.92, y: h - 38))
                backWave.addLine(to: CGPoint(x: w + 10, y: h))
                backWave.closeSubpath()
                ctx.fill(backWave, with: .color(waveTone.opacity(0.11)))

                // 4. Sweeping Ukiyo-e Curling Crest (homage to Great Wave & indigo wave motifs)
                var crest = Path()
                crest.move(to: CGPoint(x: -8, y: h + 4))
                crest.addLine(to: CGPoint(x: -8, y: h - 102))
                crest.addCurve(
                    to: CGPoint(x: w * 0.44, y: h - 122),
                    control1: CGPoint(x: w * 0.12, y: h - 134),
                    control2: CGPoint(x: w * 0.32, y: h - 140)
                )
                crest.addCurve(
                    to: CGPoint(x: w * 0.34, y: h - 98),
                    control1: CGPoint(x: w * 0.50, y: h - 110),
                    control2: CGPoint(x: w * 0.44, y: h - 92)
                )
                crest.addCurve(
                    to: CGPoint(x: w * 0.24, y: h - 104),
                    control1: CGPoint(x: w * 0.29, y: h - 96),
                    control2: CGPoint(x: w * 0.24, y: h - 100)
                )
                crest.addCurve(
                    to: CGPoint(x: w * 0.38, y: h - 76),
                    control1: CGPoint(x: w * 0.26, y: h - 88),
                    control2: CGPoint(x: w * 0.30, y: h - 80)
                )
                crest.addQuadCurve(
                    to: CGPoint(x: w * 0.86, y: h - 22),
                    control: CGPoint(x: w * 0.58, y: h - 54)
                )
                crest.addQuadCurve(
                    to: CGPoint(x: w + 8, y: h - 34),
                    control: CGPoint(x: w * 0.95, y: h - 20)
                )
                crest.addLine(to: CGPoint(x: w + 8, y: h + 4))
                crest.closeSubpath()
                ctx.fill(crest, with: .color(waveTone.opacity(0.18)))
                ctx.stroke(
                    crest,
                    with: .color(waveTone.opacity(0.28)),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
                )

                // Inner flowing wave striation lines
                var striation = Path()
                striation.move(to: CGPoint(x: 4, y: h - 68))
                striation.addCurve(
                    to: CGPoint(x: w * 0.56, y: h - 20),
                    control1: CGPoint(x: w * 0.22, y: h - 82),
                    control2: CGPoint(x: w * 0.36, y: h - 42)
                )
                ctx.stroke(
                    striation,
                    with: .color(Color(red: 0.99, green: 0.97, blue: 0.92).opacity(0.55)),
                    style: StrokeStyle(lineWidth: 1.8, lineCap: .round)
                )

                // Sea spray foam droplets curling off the wave tip
                let droplets: [(CGFloat, CGFloat, CGFloat)] = [
                    (w * 0.49, h - 120, 3.0),
                    (w * 0.54, h - 110, 2.2),
                    (w * 0.45, h - 134, 2.0),
                    (w * 0.58, h - 98,  1.8),
                    (w * 0.39, h - 136, 1.8),
                ]
                for (dx, dy, dr) in droplets {
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: dx - dr, y: dy - dr, width: dr * 2, height: dr * 2)),
                        with: .color(waveTone.opacity(0.26))
                    )
                }
            }
            .clipped()
            .drawingGroup()
            .allowsHitTesting(false)
        }
        .clipped()
    }
}

/// Warm aged-washi parchment Seigaiha backdrop (inspired by the vintage Great Wave sky)
/// for framing the center Island Board and the Setup screen.
public struct CenterStageBackdropView: View {
    public init() {}

    public var body: some View {
        ZStack {
            SeigaihaPatternCanvas(
                radius: 28,
                topColor: Color(red: 0.968, green: 0.946, blue: 0.896),
                bottomColor: Color(red: 0.942, green: 0.912, blue: 0.848),
                strokeColor: Color(red: 0.66, green: 0.56, blue: 0.41),
                highlightColor: Color(red: 1.0, green: 0.985, blue: 0.95),
                strokeOpacity: 0.20,
                highlightOpacity: 0.35
            )

            // Delicate top-corner kumo cloud wisps
            Canvas { ctx, size in
                guard size.width > 200, size.height > 120 else { return }
                let cloudStroke = Color(red: 0.56, green: 0.47, blue: 0.35).opacity(0.24)
                let style = StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)

                var leftCloud = Path()
                leftCloud.move(to: CGPoint(x: 24, y: 26))
                leftCloud.addLine(to: CGPoint(x: 112, y: 26))
                leftCloud.addCurve(to: CGPoint(x: 112, y: 38), control1: CGPoint(x: 124, y: 26), control2: CGPoint(x: 124, y: 38))
                leftCloud.addLine(to: CGPoint(x: 56, y: 38))
                leftCloud.addCurve(to: CGPoint(x: 56, y: 50), control1: CGPoint(x: 44, y: 38), control2: CGPoint(x: 44, y: 50))
                leftCloud.addLine(to: CGPoint(x: 98, y: 50))
                ctx.stroke(leftCloud, with: .color(cloudStroke), style: style)

                var rightCloud = Path()
                let rx = size.width - 24
                rightCloud.move(to: CGPoint(x: rx, y: 28))
                rightCloud.addLine(to: CGPoint(x: rx - 94, y: 28))
                rightCloud.addCurve(to: CGPoint(x: rx - 94, y: 40), control1: CGPoint(x: rx - 106, y: 28), control2: CGPoint(x: rx - 106, y: 40))
                rightCloud.addLine(to: CGPoint(x: rx - 46, y: 40))
                rightCloud.addCurve(to: CGPoint(x: rx - 46, y: 52), control1: CGPoint(x: rx - 34, y: 40), control2: CGPoint(x: rx - 34, y: 52))
                rightCloud.addLine(to: CGPoint(x: rx - 82, y: 52))
                ctx.stroke(rightCloud, with: .color(cloudStroke), style: style)
            }
            .clipped()
            .drawingGroup()
            .allowsHitTesting(false)
        }
        .clipped()
    }
}
