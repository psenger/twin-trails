import CoreGraphics
import Foundation

public struct SVGColor: Equatable, Sendable {
    public let r: CGFloat
    public let g: CGFloat
    public let b: CGFloat
    public let a: CGFloat

    public init(r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat = 1.0) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    public var cgColor: CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    public static func parse(_ raw: String) -> SVGColor? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch s {
        case "none", "transparent":
            return nil
        case "black":
            return SVGColor(r: 0, g: 0, b: 0)
        case "white":
            return SVGColor(r: 1, g: 1, b: 1)
        case "red":
            return SVGColor(r: 1, g: 0, b: 0)
        case "green":
            return SVGColor(r: 0, g: 0.5, b: 0)
        case "blue":
            return SVGColor(r: 0, g: 0, b: 1)
        default:
            break
        }
        guard s.hasPrefix("#") else { return nil }
        let hex = String(s.dropFirst())
        var value: UInt64 = 0
        guard Scanner(string: hex).scanHexInt64(&value) else { return nil }

        switch hex.count {
        case 3:
            let r = CGFloat((value >> 8) & 0xF) / 15.0
            let g = CGFloat((value >> 4) & 0xF) / 15.0
            let b = CGFloat(value & 0xF) / 15.0
            return SVGColor(r: r, g: g, b: b)
        case 6:
            let r = CGFloat((value >> 16) & 0xFF) / 255.0
            let g = CGFloat((value >> 8) & 0xFF) / 255.0
            let b = CGFloat(value & 0xFF) / 255.0
            return SVGColor(r: r, g: g, b: b)
        case 8:
            let r = CGFloat((value >> 24) & 0xFF) / 255.0
            let g = CGFloat((value >> 16) & 0xFF) / 255.0
            let b = CGFloat((value >> 8) & 0xFF) / 255.0
            let a = CGFloat(value & 0xFF) / 255.0
            return SVGColor(r: r, g: g, b: b, a: a)
        default:
            return nil
        }
    }
}

public enum SVGPaint: Equatable, Sendable {
    case none
    case color(SVGColor)
    case gradient(id: String)
}

public struct SVGGradientStop: Equatable, Sendable {
    public let offset: CGFloat
    public let color: SVGColor
}

public struct SVGLinearGradient: Equatable, Sendable {
    public let id: String
    public let x1: CGFloat
    public let y1: CGFloat
    public let x2: CGFloat
    public let y2: CGFloat
    public let stops: [SVGGradientStop]
}

public struct SVGStyle: Equatable, Sendable {
    public var fill: SVGPaint?
    public var fillOpacity: CGFloat?
    public var stroke: SVGPaint?
    public var strokeOpacity: CGFloat?
    public var strokeWidth: CGFloat?
    public var lineCap: CGLineCap?
    public var lineJoin: CGLineJoin?
    public var dashArray: [CGFloat]?
    public var opacity: CGFloat?
    public var fontSize: CGFloat?
    public var fontWeight: String?
    public var textAnchor: String?

    public init() {}

    public func merging(over parent: SVGStyle) -> SVGStyle {
        var result = parent
        if let v = fill { result.fill = v }
        if let v = fillOpacity { result.fillOpacity = v }
        if let v = stroke { result.stroke = v }
        if let v = strokeOpacity { result.strokeOpacity = v }
        if let v = strokeWidth { result.strokeWidth = v }
        if let v = lineCap { result.lineCap = v }
        if let v = lineJoin { result.lineJoin = v }
        if let v = dashArray { result.dashArray = v }
        if let v = opacity { result.opacity = v }
        if let v = fontSize { result.fontSize = v }
        if let v = fontWeight { result.fontWeight = v }
        if let v = textAnchor { result.textAnchor = v }
        return result
    }
}

public indirect enum SVGNode: Equatable, Sendable {
    case group(children: [SVGNode], style: SVGStyle, transform: CGAffineTransform)
    case path(d: String, style: SVGStyle, transform: CGAffineTransform)
    case rect(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, rx: CGFloat, ry: CGFloat, style: SVGStyle, transform: CGAffineTransform)
    case circle(cx: CGFloat, cy: CGFloat, r: CGFloat, style: SVGStyle, transform: CGAffineTransform)
    case ellipse(cx: CGFloat, cy: CGFloat, rx: CGFloat, ry: CGFloat, style: SVGStyle, transform: CGAffineTransform)
    case line(x1: CGFloat, y1: CGFloat, x2: CGFloat, y2: CGFloat, style: SVGStyle, transform: CGAffineTransform)
    case polygon(points: [CGPoint], closed: Bool, style: SVGStyle, transform: CGAffineTransform)
    case text(content: String, x: CGFloat, y: CGFloat, style: SVGStyle, transform: CGAffineTransform)
}

public struct SVGDocument: Equatable, Sendable {
    public let viewBox: CGRect
    public let gradients: [String: SVGLinearGradient]
    public let nodes: [SVGNode]

    public init(viewBox: CGRect, gradients: [String: SVGLinearGradient], nodes: [SVGNode]) {
        self.viewBox = viewBox
        self.gradients = gradients
        self.nodes = nodes
    }

    public var isEmpty: Bool {
        nodes.isEmpty || viewBox.width <= 0 || viewBox.height <= 0
    }
}

public enum SVGParseError: Error, LocalizedError, Equatable, Sendable {
    case invalidXML(String)
    case missingRootSVG
    case invalidViewBox

    public var errorDescription: String? {
        switch self {
        case .invalidXML(let msg): return "Invalid SVG XML: \(msg)"
        case .missingRootSVG: return "Missing root <svg> element."
        case .invalidViewBox: return "Missing or invalid viewBox/dimensions on <svg>."
        }
    }
}
