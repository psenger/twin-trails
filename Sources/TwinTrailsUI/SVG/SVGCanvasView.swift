import AppKit
import CoreGraphics
import Foundation
import SwiftUI
import TwinTrailsEngine

public enum SVGAssetName: String, CaseIterable, Sendable {
    // Master island board
    case boardIsland = "board-island"

    // Meeples
    case meeplePurplePilgrim = "meeple-purple-pilgrim"
    case meeplePurpleMerchant = "meeple-purple-merchant"
    case meeplePurpleArtist = "meeple-purple-artist"
    case meepleGreenPilgrim = "meeple-green-pilgrim"
    case meepleGreenMerchant = "meeple-green-merchant"
    case meepleGreenArtist = "meeple-green-artist"

    // Player Avatars (8 stylized archetypes × Purple & Green)
    case avatarPurpleRonin = "avatar-purple-ronin"
    case avatarPurpleSamurai = "avatar-purple-samurai"
    case avatarPurpleShinobi = "avatar-purple-shinobi"
    case avatarPurpleMaiko = "avatar-purple-maiko"
    case avatarPurpleKitsune = "avatar-purple-kitsune"
    case avatarPurpleZenMonk = "avatar-purple-zen-monk"
    case avatarPurpleTengu = "avatar-purple-tengu"
    case avatarPurpleOnnaMusha = "avatar-purple-onna-musha"
    case avatarGreenRonin = "avatar-green-ronin"
    case avatarGreenSamurai = "avatar-green-samurai"
    case avatarGreenShinobi = "avatar-green-shinobi"
    case avatarGreenMaiko = "avatar-green-maiko"
    case avatarGreenKitsune = "avatar-green-kitsune"
    case avatarGreenZenMonk = "avatar-green-zen-monk"
    case avatarGreenTengu = "avatar-green-tengu"
    case avatarGreenOnnaMusha = "avatar-green-onna-musha"

    // Custom Character Dice
    case diePilgrim1 = "die-pilgrim-1"
    case diePilgrim2 = "die-pilgrim-2"
    case diePilgrim3 = "die-pilgrim-3"
    case dieMerchant1 = "die-merchant-1"
    case dieMerchant2 = "die-merchant-2"
    case dieMerchant3 = "die-merchant-3"
    case dieArtist1 = "die-artist-1"
    case dieArtist2 = "die-artist-2"
    case dieArtist3 = "die-artist-3"

    // Wares
    case wareKimono = "ware-kimono"
    case warePottery = "ware-pottery"
    case wareDoll = "ware-doll"
    case wareFan = "ware-fan"

    // Landscapes & Painting Back
    case landscapeMountain = "landscape-mountain"
    case landscapeWaterfall = "landscape-waterfall"
    case landscapeBamboo = "landscape-bamboo"
    case landscapeMoon = "landscape-moon"
    case paintingBack = "painting-back"

    // Wave Tiles
    case waveTranquilPilgrim = "wave-tranquil-pilgrim"
    case waveHastyPilgrim = "wave-hasty-pilgrim"
    case waveCraftyMerchant = "wave-crafty-merchant"
    case waveRobustMerchant = "wave-robust-merchant"
    case waveProficientArtist = "wave-proficient-artist"
    case waveInspiredArtist = "wave-inspired-artist"

    // Tokens & Board Icons
    case tokenHotSpring = "token-hot-spring"
    case tokenCoin1 = "token-coin-1"
    case tokenCoin5 = "token-coin-5"
    case tokenCoinKanei1 = "token-coin-kanei-1"
    case tokenCoinKaneiWave = "token-coin-kanei-wave"
    case tokenCoinKanei2 = "token-coin-kanei-2"
    case tokenCoinKaneiBun = "token-coin-kanei-bun"
    case tokenCoinKanei3 = "token-coin-kanei-3"
    case tokenCoinKaneiPlain = "token-coin-kanei-plain"
    case tokenGoldSlab = "token-gold-slab"
    case tokenGoldBar1 = "token-gold-bar-1"
    case tokenGoldBar2 = "token-gold-bar-2"
    case tokenGoldBar3 = "token-gold-bar-3"
    case tokenGoldBar4 = "token-gold-bar-4"
    case tokenGoldBar5 = "token-gold-bar-5"
    case tokenGoldBar6 = "token-gold-bar-6"
    case iconTemple = "icon-temple"
    case iconGarden = "icon-garden"
    case iconSeashore = "icon-seashore"
    case iconMountainTown = "icon-mountain-town"
    case iconCompass = "icon-compass"

    public static func meeple(color: PlayerColor, character: CharacterType) -> SVGAssetName {
        switch (color, character) {
        case (.purple, .pilgrim): return .meeplePurplePilgrim
        case (.purple, .merchant): return .meeplePurpleMerchant
        case (.purple, .artist): return .meeplePurpleArtist
        case (.green, .pilgrim): return .meepleGreenPilgrim
        case (.green, .merchant): return .meepleGreenMerchant
        case (.green, .artist): return .meepleGreenArtist
        }
    }

    /// Dedicated avatar icon for player header cards, handoff prompts, action banners, and setup/endgame displays.
    public static func playerAvatar(for color: PlayerColor, avatar: PlayerAvatar) -> SVGAssetName {
        switch (color, avatar) {
        case (.purple, .ronin): return .avatarPurpleRonin
        case (.purple, .samurai): return .avatarPurpleSamurai
        case (.purple, .shinobi): return .avatarPurpleShinobi
        case (.purple, .maiko): return .avatarPurpleMaiko
        case (.purple, .kitsune): return .avatarPurpleKitsune
        case (.purple, .zenMonk): return .avatarPurpleZenMonk
        case (.purple, .tengu): return .avatarPurpleTengu
        case (.purple, .onnaMusha): return .avatarPurpleOnnaMusha
        case (.green, .ronin): return .avatarGreenRonin
        case (.green, .samurai): return .avatarGreenSamurai
        case (.green, .shinobi): return .avatarGreenShinobi
        case (.green, .maiko): return .avatarGreenMaiko
        case (.green, .kitsune): return .avatarGreenKitsune
        case (.green, .zenMonk): return .avatarGreenZenMonk
        case (.green, .tengu): return .avatarGreenTengu
        case (.green, .onnaMusha): return .avatarGreenOnnaMusha
        }
    }

    public static func die(character: CharacterType, value: Int) -> SVGAssetName {
        let clamped = max(1, min(3, value))
        switch (character, clamped) {
        case (.pilgrim, 1): return .diePilgrim1
        case (.pilgrim, 2): return .diePilgrim2
        case (.pilgrim, _): return .diePilgrim3
        case (.merchant, 1): return .dieMerchant1
        case (.merchant, 2): return .dieMerchant2
        case (.merchant, _): return .dieMerchant3
        case (.artist, 1): return .dieArtist1
        case (.artist, 2): return .dieArtist2
        case (.artist, _): return .dieArtist3
        }
    }

    public static func ware(_ type: WareType) -> SVGAssetName {
        switch type {
        case .kimono: return .wareKimono
        case .pottery: return .warePottery
        case .doll: return .wareDoll
        case .fan: return .wareFan
        }
    }

    public static func landscape(_ type: LandscapeType) -> SVGAssetName {
        switch type {
        case .mountain: return .landscapeMountain
        case .waterfall: return .landscapeWaterfall
        case .bamboo: return .landscapeBamboo
        case .moon: return .landscapeMoon
        }
    }

    public static func wave(_ power: WaveTilePower) -> SVGAssetName {
        switch power {
        case .tranquilPilgrim: return .waveTranquilPilgrim
        case .hastyPilgrim: return .waveHastyPilgrim
        case .craftyMerchant: return .waveCraftyMerchant
        case .robustMerchant: return .waveRobustMerchant
        case .proficientArtist: return .waveProficientArtist
        case .inspiredArtist: return .waveInspiredArtist
        }
    }

    public static let coinVariants: [SVGAssetName] = [
        .tokenCoinKanei1,
        .tokenCoinKaneiWave,
        .tokenCoinKanei2,
        .tokenCoinKaneiBun,
        .tokenCoinKanei3,
        .tokenCoinKaneiPlain
    ]

    public static let goldBarVariants: [SVGAssetName] = [
        .tokenGoldBar1,
        .tokenGoldBar2,
        .tokenGoldBar3,
        .tokenGoldBar4,
        .tokenGoldBar5,
        .tokenGoldBar6
    ]

    public static func coinVariant(for index: Int) -> SVGAssetName {
        let count = coinVariants.count
        let safeIndex = ((index % count) + count) % count
        return coinVariants[safeIndex]
    }

    public static func goldBarVariant(for index: Int) -> SVGAssetName {
        let count = goldBarVariants.count
        let safeIndex = ((index % count) + count) % count
        return goldBarVariants[safeIndex]
    }
}

public final class SVGBundleRegistry: @unchecked Sendable {
    public static let shared = SVGBundleRegistry()

    private let lock = NSLock()
    private var cache: [SVGAssetName: SVGDocument] = [:]

    public func url(for asset: SVGAssetName) -> URL? {
        if let direct = Bundle.module.url(forResource: asset.rawValue, withExtension: "svg", subdirectory: "SVG") {
            return direct
        }
        return Bundle.module.url(forResource: asset.rawValue, withExtension: "svg")
    }

    public func document(for asset: SVGAssetName) throws -> SVGDocument {
        lock.lock()
        if let cached = cache[asset] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        guard let url = url(for: asset) else {
            throw SVGParseError.invalidXML("Missing bundled SVG resource: \(asset.rawValue).svg")
        }
        let doc = try SVGParser.parse(url: url)

        lock.lock()
        cache[asset] = doc
        lock.unlock()
        return doc
    }
}

public enum SVGCGContextRenderer {
    public static func draw(_ document: SVGDocument, in ctx: CGContext, rect: CGRect) {
        guard !document.isEmpty, rect.width > 0, rect.height > 0 else { return }

        let vb = document.viewBox
        let scale = min(rect.width / vb.width, rect.height / vb.height)
        let drawW = vb.width * scale
        let drawH = vb.height * scale
        let offsetX = rect.minX + (rect.width - drawW) / 2.0
        let offsetY = rect.minY + (rect.height - drawH) / 2.0

        ctx.saveGState()
        ctx.translateBy(x: offsetX, y: offsetY)
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: -vb.minX, y: -vb.minY)

        var defaultStyle = SVGStyle()
        defaultStyle.fill = .color(SVGColor(r: 0, g: 0, b: 0))
        defaultStyle.stroke = SVGPaint.none
        defaultStyle.strokeWidth = 1.0
        defaultStyle.opacity = 1.0

        for node in document.nodes {
            drawNode(node, parentStyle: defaultStyle, gradients: document.gradients, in: ctx)
        }
        ctx.restoreGState()
    }

    private static func drawNode(
        _ node: SVGNode,
        parentStyle: SVGStyle,
        gradients: [String: SVGLinearGradient],
        in ctx: CGContext
    ) {
        switch node {
        case .group(let children, let ownStyle, let transform):
            let merged = ownStyle.merging(over: parentStyle)
            ctx.saveGState()
            if let op = ownStyle.opacity {
                ctx.setAlpha(op)
            }
            ctx.concatenate(transform)
            for child in children {
                drawNode(child, parentStyle: merged, gradients: gradients, in: ctx)
            }
            ctx.restoreGState()

        case .path(let d, let ownStyle, let transform):
            let cgPath = SVGPathParser.cgPath(from: d)
            renderPath(cgPath, ownStyle: ownStyle, parentStyle: parentStyle, transform: transform, gradients: gradients, in: ctx)

        case .rect(let x, let y, let width, let height, let rx, let ry, let ownStyle, let transform):
            let r = CGRect(x: x, y: y, width: width, height: height)
            let cgPath: CGPath
            if rx > 0 || ry > 0 {
                cgPath = CGPath(roundedRect: r, cornerWidth: min(rx, width / 2), cornerHeight: min(ry, height / 2), transform: nil)
            } else {
                cgPath = CGPath(rect: r, transform: nil)
            }
            renderPath(cgPath, ownStyle: ownStyle, parentStyle: parentStyle, transform: transform, gradients: gradients, in: ctx)

        case .circle(let cx, let cy, let r, let ownStyle, let transform):
            let cgPath = CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2), transform: nil)
            renderPath(cgPath, ownStyle: ownStyle, parentStyle: parentStyle, transform: transform, gradients: gradients, in: ctx)

        case .ellipse(let cx, let cy, let rx, let ry, let ownStyle, let transform):
            let cgPath = CGPath(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2), transform: nil)
            renderPath(cgPath, ownStyle: ownStyle, parentStyle: parentStyle, transform: transform, gradients: gradients, in: ctx)

        case .line(let x1, let y1, let x2, let y2, let ownStyle, let transform):
            let mp = CGMutablePath()
            mp.move(to: CGPoint(x: x1, y: y1))
            mp.addLine(to: CGPoint(x: x2, y: y2))
            renderPath(mp, ownStyle: ownStyle, parentStyle: parentStyle, transform: transform, gradients: gradients, in: ctx)

        case .polygon(let points, let closed, let ownStyle, let transform):
            guard let first = points.first else { return }
            let mp = CGMutablePath()
            mp.move(to: first)
            for p in points.dropFirst() {
                mp.addLine(to: p)
            }
            if closed { mp.closeSubpath() }
            renderPath(mp, ownStyle: ownStyle, parentStyle: parentStyle, transform: transform, gradients: gradients, in: ctx)

        case .text(let content, let x, let y, let ownStyle, let transform):
            let style = ownStyle.merging(over: parentStyle)
            ctx.saveGState()
            ctx.concatenate(transform)
            if let op = ownStyle.opacity {
                ctx.setAlpha(op)
            }
            let fontSize = style.fontSize ?? 14
            let isBold = (style.fontWeight?.lowercased() == "bold") || (Int(style.fontWeight ?? "") ?? 400) >= 600
            let font = NSFont.systemFont(ofSize: fontSize, weight: isBold ? .bold : .medium)
            let nsColor: NSColor
            if case .color(let c) = style.fill {
                nsColor = NSColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: c.a * (style.fillOpacity ?? 1.0))
            } else {
                nsColor = .black
            }
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: nsColor
            ]
            let attrStr = NSAttributedString(string: content, attributes: attrs)
            let size = attrStr.size()
            let drawX: CGFloat
            switch style.textAnchor?.lowercased() {
            case "middle": drawX = x - size.width / 2.0
            case "end": drawX = x - size.width
            default: drawX = x
            }
            let drawY = y - font.ascender

            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
            attrStr.draw(at: NSPoint(x: drawX, y: drawY))
            NSGraphicsContext.restoreGraphicsState()
            ctx.restoreGState()
        }
    }

    private static func renderPath(
        _ cgPath: CGPath,
        ownStyle: SVGStyle,
        parentStyle: SVGStyle,
        transform: CGAffineTransform,
        gradients: [String: SVGLinearGradient],
        in ctx: CGContext
    ) {
        let style = ownStyle.merging(over: parentStyle)
        ctx.saveGState()
        ctx.concatenate(transform)
        if let op = ownStyle.opacity {
            ctx.setAlpha(op)
        }

        // Fill
        if let fill = style.fill {
            switch fill {
            case .none:
                break
            case .color(let c):
                let alpha = c.a * (style.fillOpacity ?? 1.0)
                ctx.setFillColor(CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: alpha))
                ctx.addPath(cgPath)
                ctx.fillPath()
            case .gradient(let id):
                if let grad = gradients[id], !grad.stops.isEmpty {
                    let bbox = cgPath.boundingBoxOfPath
                    if bbox.width > 0 && bbox.height > 0 {
                        ctx.saveGState()
                        if let fo = style.fillOpacity {
                            ctx.setAlpha(fo)
                        }
                        ctx.addPath(cgPath)
                        ctx.clip()
                        let colors = grad.stops.map(\.color.cgColor) as CFArray
                        let locations = grad.stops.map(\.offset)
                        if let cgGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
                            let start = CGPoint(x: bbox.minX + grad.x1 * bbox.width, y: bbox.minY + grad.y1 * bbox.height)
                            let end = CGPoint(x: bbox.minX + grad.x2 * bbox.width, y: bbox.minY + grad.y2 * bbox.height)
                            ctx.drawLinearGradient(cgGrad, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                        }
                        ctx.restoreGState()
                    }
                }
            }
        }

        // Stroke
        if let stroke = style.stroke, case .color(let c) = stroke {
            let width = style.strokeWidth ?? 1.0
            if width > 0 {
                let alpha = c.a * (style.strokeOpacity ?? 1.0)
                ctx.setStrokeColor(CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: alpha))
                ctx.setLineWidth(width)
                if let cap = style.lineCap { ctx.setLineCap(cap) }
                if let join = style.lineJoin { ctx.setLineJoin(join) }
                if let dash = style.dashArray, !dash.isEmpty {
                    ctx.setLineDash(phase: 0, lengths: dash)
                }
                ctx.addPath(cgPath)
                ctx.strokePath()
            }
        }

        ctx.restoreGState()
    }
}

public struct SVGAssetView: View {
    public let asset: SVGAssetName

    public init(_ asset: SVGAssetName) {
        self.asset = asset
    }

    public var body: some View {
        Canvas { context, size in
            guard let doc = try? SVGBundleRegistry.shared.document(for: asset) else { return }
            context.withCGContext { cgContext in
                SVGCGContextRenderer.draw(doc, in: cgContext, rect: CGRect(origin: .zero, size: size))
            }
        }
    }
}
