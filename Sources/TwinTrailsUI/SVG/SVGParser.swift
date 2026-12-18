import CoreGraphics
import Foundation

public enum SVGParser {
    public static func parse(data: Data) throws -> SVGDocument {
        let delegate = SVGXMLParserDelegate()
        let xmlParser = XMLParser(data: data)
        xmlParser.delegate = delegate
        guard xmlParser.parse() else {
            let reason = xmlParser.parserError?.localizedDescription ?? "Unknown XML error"
            throw SVGParseError.invalidXML(reason)
        }
        guard let viewBox = delegate.viewBox, viewBox.width > 0, viewBox.height > 0 else {
            throw SVGParseError.invalidViewBox
        }
        return SVGDocument(viewBox: viewBox, gradients: delegate.gradients, nodes: delegate.rootNodes)
    }

    public static func parse(string: String) throws -> SVGDocument {
        guard let data = string.data(using: .utf8) else {
            throw SVGParseError.invalidXML("Non-UTF8 string")
        }
        return try parse(data: data)
    }

    public static func parse(url: URL) throws -> SVGDocument {
        let data = try Data(contentsOf: url)
        return try parse(data: data)
    }
}

// MARK: - XMLParser Delegate

private final class SVGXMLParserDelegate: NSObject, XMLParserDelegate {
    var viewBox: CGRect?
    var gradients: [String: SVGLinearGradient] = [:]
    var rootNodes: [SVGNode] = []

    private struct GroupBuilder {
        var style: SVGStyle
        var transform: CGAffineTransform
        var children: [SVGNode] = []
    }

    private struct GradientBuilder {
        var id: String
        var x1: CGFloat
        var y1: CGFloat
        var x2: CGFloat
        var y2: CGFloat
        var stops: [SVGGradientStop] = []
    }

    private struct TextBuilder {
        var x: CGFloat
        var y: CGFloat
        var style: SVGStyle
        var transform: CGAffineTransform
        var buffer: String = ""
    }

    private var groupStack: [GroupBuilder] = []
    private var currentGradient: GradientBuilder?
    private var currentText: TextBuilder?
    private var inDefs = false

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes: [String: String] = [:]
    ) {
        let tag = elementName.lowercased()
        switch tag {
        case "svg":
            if let vb = attributes["viewBox"] {
                let nums = parseNumbers(vb)
                if nums.count == 4 {
                    viewBox = CGRect(x: nums[0], y: nums[1], width: nums[2], height: nums[3])
                }
            } else if let w = parseDimension(attributes["width"]), let h = parseDimension(attributes["height"]) {
                viewBox = CGRect(x: 0, y: 0, width: w, height: h)
            }

        case "defs":
            inDefs = true

        case "lineargradient":
            guard let id = attributes["id"] else { return }
            let x1 = parsePercentOrNumber(attributes["x1"], default: 0)
            let y1 = parsePercentOrNumber(attributes["y1"], default: 0)
            let x2 = parsePercentOrNumber(attributes["x2"], default: 1)
            let y2 = parsePercentOrNumber(attributes["y2"], default: 0)
            currentGradient = GradientBuilder(id: id, x1: x1, y1: y1, x2: x2, y2: y2)

        case "stop":
            guard var grad = currentGradient else { return }
            let offset = parsePercentOrNumber(attributes["offset"], default: 0)
            let rawColor = attributes["stop-color"] ?? "#000000"
            let stopOpacity = parseNumber(attributes["stop-opacity"]) ?? 1.0
            if let base = SVGColor.parse(rawColor) {
                let c = SVGColor(r: base.r, g: base.g, b: base.b, a: base.a * stopOpacity)
                grad.stops.append(SVGGradientStop(offset: offset, color: c))
                currentGradient = grad
            }

        case "g":
            guard !inDefs else { return }
            let style = parseStyle(attributes)
            let transform = parseTransform(attributes["transform"])
            groupStack.append(GroupBuilder(style: style, transform: transform))

        case "path":
            guard !inDefs, let d = attributes["d"] else { return }
            appendNode(.path(d: d, style: parseStyle(attributes), transform: parseTransform(attributes["transform"])))

        case "rect":
            guard !inDefs else { return }
            let x = parseNumber(attributes["x"]) ?? 0
            let y = parseNumber(attributes["y"]) ?? 0
            let w = parseNumber(attributes["width"]) ?? 0
            let h = parseNumber(attributes["height"]) ?? 0
            let rx = parseNumber(attributes["rx"]) ?? parseNumber(attributes["ry"]) ?? 0
            let ry = parseNumber(attributes["ry"]) ?? rx
            appendNode(.rect(x: x, y: y, width: w, height: h, rx: rx, ry: ry, style: parseStyle(attributes), transform: parseTransform(attributes["transform"])))

        case "circle":
            guard !inDefs else { return }
            let cx = parseNumber(attributes["cx"]) ?? 0
            let cy = parseNumber(attributes["cy"]) ?? 0
            let r = parseNumber(attributes["r"]) ?? 0
            appendNode(.circle(cx: cx, cy: cy, r: r, style: parseStyle(attributes), transform: parseTransform(attributes["transform"])))

        case "ellipse":
            guard !inDefs else { return }
            let cx = parseNumber(attributes["cx"]) ?? 0
            let cy = parseNumber(attributes["cy"]) ?? 0
            let rx = parseNumber(attributes["rx"]) ?? 0
            let ry = parseNumber(attributes["ry"]) ?? 0
            appendNode(.ellipse(cx: cx, cy: cy, rx: rx, ry: ry, style: parseStyle(attributes), transform: parseTransform(attributes["transform"])))

        case "line":
            guard !inDefs else { return }
            let x1 = parseNumber(attributes["x1"]) ?? 0
            let y1 = parseNumber(attributes["y1"]) ?? 0
            let x2 = parseNumber(attributes["x2"]) ?? 0
            let y2 = parseNumber(attributes["y2"]) ?? 0
            appendNode(.line(x1: x1, y1: y1, x2: x2, y2: y2, style: parseStyle(attributes), transform: parseTransform(attributes["transform"])))

        case "polygon", "polyline":
            guard !inDefs, let rawPoints = attributes["points"] else { return }
            let nums = parseNumbers(rawPoints)
            var pts: [CGPoint] = []
            var i = 0
            while i + 1 < nums.count {
                pts.append(CGPoint(x: nums[i], y: nums[i + 1]))
                i += 2
            }
            appendNode(.polygon(points: pts, closed: tag == "polygon", style: parseStyle(attributes), transform: parseTransform(attributes["transform"])))

        case "text":
            guard !inDefs else { return }
            let x = parseNumber(attributes["x"]) ?? 0
            let y = parseNumber(attributes["y"]) ?? 0
            currentText = TextBuilder(x: x, y: y, style: parseStyle(attributes), transform: parseTransform(attributes["transform"]))

        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if currentText != nil {
            currentText?.buffer.append(string)
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let tag = elementName.lowercased()
        switch tag {
        case "defs":
            inDefs = false
        case "lineargradient":
            if let grad = currentGradient {
                gradients[grad.id] = SVGLinearGradient(
                    id: grad.id,
                    x1: grad.x1,
                    y1: grad.y1,
                    x2: grad.x2,
                    y2: grad.y2,
                    stops: grad.stops
                )
            }
            currentGradient = nil
        case "g":
            if !inDefs, let built = groupStack.popLast() {
                appendNode(.group(children: built.children, style: built.style, transform: built.transform))
            }
        case "text":
            if let text = currentText {
                let trimmed = text.buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    appendNode(.text(content: trimmed, x: text.x, y: text.y, style: text.style, transform: text.transform))
                }
            }
            currentText = nil
        default:
            break
        }
    }

    private func appendNode(_ node: SVGNode) {
        if var top = groupStack.popLast() {
            top.children.append(node)
            groupStack.append(top)
        } else {
            rootNodes.append(node)
        }
    }

    // MARK: - Attribute Helpers

    private func parseStyle(_ attrs: [String: String]) -> SVGStyle {
        var style = SVGStyle()
        if let fill = attrs["fill"] {
            style.fill = parsePaint(fill)
        }
        if let v = parseNumber(attrs["fill-opacity"]) {
            style.fillOpacity = v
        }
        if let stroke = attrs["stroke"] {
            style.stroke = parsePaint(stroke)
        }
        if let v = parseNumber(attrs["stroke-opacity"]) {
            style.strokeOpacity = v
        }
        if let v = parseNumber(attrs["stroke-width"]) {
            style.strokeWidth = v
        }
        if let cap = attrs["stroke-linecap"]?.lowercased() {
            switch cap {
            case "round": style.lineCap = .round
            case "square": style.lineCap = .square
            default: style.lineCap = .butt
            }
        }
        if let join = attrs["stroke-linejoin"]?.lowercased() {
            switch join {
            case "round": style.lineJoin = .round
            case "bevel": style.lineJoin = .bevel
            default: style.lineJoin = .miter
            }
        }
        if let dash = attrs["stroke-dasharray"], dash.lowercased() != "none" {
            let nums = parseNumbers(dash)
            if !nums.isEmpty { style.dashArray = nums }
        }
        if let v = parseNumber(attrs["opacity"]) {
            style.opacity = v
        }
        if let v = parseDimension(attrs["font-size"]) {
            style.fontSize = v
        }
        if let w = attrs["font-weight"] {
            style.fontWeight = w
        }
        if let anchor = attrs["text-anchor"] {
            style.textAnchor = anchor
        }
        return style
    }

    private func parsePaint(_ raw: String) -> SVGPaint {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased() == "none" { return .none }
        if s.hasPrefix("url(#"), s.hasSuffix(")") {
            let id = String(s.dropFirst(5).dropLast(1))
            return .gradient(id: id)
        }
        if let color = SVGColor.parse(s) {
            return .color(color)
        }
        return .none
    }

    private func parseNumber(_ raw: String?) -> CGFloat? {
        guard let raw else { return nil }
        return Double(raw.trimmingCharacters(in: .whitespacesAndNewlines)).map { CGFloat($0) }
    }

    private func parseDimension(_ raw: String?) -> CGFloat? {
        guard let raw else { return nil }
        let cleaned = raw.replacingOccurrences(of: "px", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        return Double(cleaned).map { CGFloat($0) }
    }

    private func parsePercentOrNumber(_ raw: String?, default fallback: CGFloat) -> CGFloat {
        guard let raw else { return fallback }
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasSuffix("%"), let num = Double(s.dropLast()) {
            return CGFloat(num / 100.0)
        }
        return Double(s).map { CGFloat($0) } ?? fallback
    }

    private func parseNumbers(_ raw: String) -> [CGFloat] {
        let separators = CharacterSet(charactersIn: " ,\t\n\r")
        return raw.components(separatedBy: separators).compactMap { Double($0).map { CGFloat($0) } }
    }

    private func parseTransform(_ raw: String?) -> CGAffineTransform {
        guard let raw, !raw.isEmpty else { return .identity }
        var result = CGAffineTransform.identity
        let pattern = #"([a-zA-Z]+)\s*\(([^)]+)\)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return .identity }
        let ns = raw as NSString
        let matches = regex.matches(in: raw, range: NSRange(location: 0, length: ns.length))
        for match in matches {
            let cmd = ns.substring(with: match.range(at: 1)).lowercased()
            let args = parseNumbers(ns.substring(with: match.range(at: 2)))
            switch cmd {
            case "translate" where args.count >= 1:
                let tx = args[0]
                let ty = args.count >= 2 ? args[1] : 0
                result = result.translatedBy(x: tx, y: ty)
            case "scale" where args.count >= 1:
                let sx = args[0]
                let sy = args.count >= 2 ? args[1] : sx
                result = result.scaledBy(x: sx, y: sy)
            case "rotate" where args.count >= 1:
                let radians = args[0] * .pi / 180.0
                if args.count >= 3 {
                    result = result.translatedBy(x: args[1], y: args[2])
                        .rotated(by: radians)
                        .translatedBy(x: -args[1], y: -args[2])
                } else {
                    result = result.rotated(by: radians)
                }
            default:
                break
            }
        }
        return result
    }
}

// MARK: - SVG Path Data Parser

public enum SVGPathParser {
    private final class PathCache: @unchecked Sendable {
        let lock = NSLock()
        var storage: [String: CGPath] = [:]
    }
    private static let cache = PathCache()

    public static func cgPath(from d: String) -> CGPath {
        cache.lock.lock()
        if let hit = cache.storage[d] {
            cache.lock.unlock()
            return hit
        }
        cache.lock.unlock()

        let built = parseCGPath(from: d)
        cache.lock.lock()
        cache.storage[d] = built
        cache.lock.unlock()
        return built
    }

    private static func parseCGPath(from d: String) -> CGPath {
        let path = CGMutablePath()
        let tokens = tokenize(d)
        var index = 0
        var command: Character = " "
        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        var lastCubicControl: CGPoint?
        var lastQuadControl: CGPoint?

        func nextNumber() -> CGFloat? {
            guard index < tokens.count, case .number(let n) = tokens[index] else { return nil }
            index += 1
            return n
        }

        while index < tokens.count {
            if case .command(let cmd) = tokens[index] {
                command = cmd
                index += 1
            }

            switch command {
            case "M", "m":
                guard let x = nextNumber(), let y = nextNumber() else { break }
                let dest = command == "m" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.move(to: dest)
                current = dest
                subpathStart = dest
                lastCubicControl = nil
                lastQuadControl = nil
                command = command == "m" ? "l" : "L"

            case "L", "l":
                guard let x = nextNumber(), let y = nextNumber() else { break }
                let dest = command == "l" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addLine(to: dest)
                current = dest
                lastCubicControl = nil
                lastQuadControl = nil

            case "H", "h":
                guard let x = nextNumber() else { break }
                let dest = CGPoint(x: command == "h" ? current.x + x : x, y: current.y)
                path.addLine(to: dest)
                current = dest
                lastCubicControl = nil
                lastQuadControl = nil

            case "V", "v":
                guard let y = nextNumber() else { break }
                let dest = CGPoint(x: current.x, y: command == "v" ? current.y + y : y)
                path.addLine(to: dest)
                current = dest
                lastCubicControl = nil
                lastQuadControl = nil

            case "C", "c":
                guard let x1 = nextNumber(), let y1 = nextNumber(),
                      let x2 = nextNumber(), let y2 = nextNumber(),
                      let x = nextNumber(), let y = nextNumber() else { break }
                let rel = command == "c"
                let c1 = rel ? CGPoint(x: current.x + x1, y: current.y + y1) : CGPoint(x: x1, y: y1)
                let c2 = rel ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let dest = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addCurve(to: dest, control1: c1, control2: c2)
                current = dest
                lastCubicControl = c2
                lastQuadControl = nil

            case "S", "s":
                guard let x2 = nextNumber(), let y2 = nextNumber(),
                      let x = nextNumber(), let y = nextNumber() else { break }
                let rel = command == "s"
                let c1: CGPoint
                if let last = lastCubicControl {
                    c1 = CGPoint(x: 2 * current.x - last.x, y: 2 * current.y - last.y)
                } else {
                    c1 = current
                }
                let c2 = rel ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let dest = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addCurve(to: dest, control1: c1, control2: c2)
                current = dest
                lastCubicControl = c2
                lastQuadControl = nil

            case "Q", "q":
                guard let x1 = nextNumber(), let y1 = nextNumber(),
                      let x = nextNumber(), let y = nextNumber() else { break }
                let rel = command == "q"
                let c1 = rel ? CGPoint(x: current.x + x1, y: current.y + y1) : CGPoint(x: x1, y: y1)
                let dest = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addQuadCurve(to: dest, control: c1)
                current = dest
                lastQuadControl = c1
                lastCubicControl = nil

            case "T", "t":
                guard let x = nextNumber(), let y = nextNumber() else { break }
                let rel = command == "t"
                let c1: CGPoint
                if let last = lastQuadControl {
                    c1 = CGPoint(x: 2 * current.x - last.x, y: 2 * current.y - last.y)
                } else {
                    c1 = current
                }
                let dest = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addQuadCurve(to: dest, control: c1)
                current = dest
                lastQuadControl = c1
                lastCubicControl = nil

            case "A", "a":
                guard let rx = nextNumber(), let ry = nextNumber(),
                      let xRot = nextNumber(), let largeArc = nextNumber(),
                      let sweep = nextNumber(), let x = nextNumber(), let y = nextNumber() else { break }
                let rel = command == "a"
                let dest = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                addSVGArc(
                    to: path,
                    from: current,
                    to: dest,
                    rx: abs(rx),
                    ry: abs(ry),
                    xAxisRotationDegrees: xRot,
                    largeArcFlag: largeArc != 0,
                    sweepFlag: sweep != 0
                )
                current = dest
                lastCubicControl = nil
                lastQuadControl = nil

            case "Z", "z":
                path.closeSubpath()
                current = subpathStart
                lastCubicControl = nil
                lastQuadControl = nil

            default:
                index += 1
            }
        }
        return path
    }

    private enum Token {
        case command(Character)
        case number(CGFloat)
    }

    private static func tokenize(_ d: String) -> [Token] {
        var tokens: [Token] = []
        let chars = Array(d)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c.isWhitespace || c == "," {
                i += 1
            } else if c.isLetter {
                tokens.append(.command(c))
                i += 1
            } else if c == "-" || c == "+" || c == "." || c.isNumber {
                var start = i
                if chars[i] == "-" || chars[i] == "+" { i += 1 }
                var hasDot = false
                while i < chars.count {
                    let ch = chars[i]
                    if ch.isNumber {
                        i += 1
                    } else if ch == "." && !hasDot {
                        hasDot = true
                        i += 1
                    } else if (ch == "e" || ch == "E") && i + 1 < chars.count {
                        i += 1
                        if chars[i] == "+" || chars[i] == "-" { i += 1 }
                    } else {
                        break
                    }
                }
                let str = String(chars[start..<i])
                if let val = Double(str) {
                    tokens.append(.number(CGFloat(val)))
                }
                start = i
            } else {
                i += 1
            }
        }
        return tokens
    }

    private static func addSVGArc(
        to path: CGMutablePath,
        from p1: CGPoint,
        to p2: CGPoint,
        rx rawRx: CGFloat,
        ry rawRy: CGFloat,
        xAxisRotationDegrees: CGFloat,
        largeArcFlag: Bool,
        sweepFlag: Bool
    ) {
        guard p1 != p2 else { return }
        guard rawRx > 0 && rawRy > 0 else {
            path.addLine(to: p2)
            return
        }

        let phi = xAxisRotationDegrees * .pi / 180.0
        let cosPhi = cos(phi)
        let sinPhi = sin(phi)

        let dx2 = (p1.x - p2.x) / 2.0
        let dy2 = (p1.y - p2.y) / 2.0
        let x1p = cosPhi * dx2 + sinPhi * dy2
        let y1p = -sinPhi * dx2 + cosPhi * dy2

        var rx = rawRx
        var ry = rawRy
        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1.0 {
            let scale = sqrt(lambda)
            rx *= scale
            ry *= scale
        }

        let rx2 = rx * rx
        let ry2 = ry * ry
        let x1p2 = x1p * x1p
        let y1p2 = y1p * y1p

        let num = max(0, rx2 * ry2 - rx2 * y1p2 - ry2 * x1p2)
        let den = rx2 * y1p2 + ry2 * x1p2
        let factor = (largeArcFlag == sweepFlag ? -1.0 : 1.0) * sqrt(den == 0 ? 0 : num / den)
        let cxp = factor * (rx * y1p / ry)
        let cyp = factor * (-ry * x1p / rx)

        let cx = cosPhi * cxp - sinPhi * cyp + (p1.x + p2.x) / 2.0
        let cy = sinPhi * cxp + cosPhi * cyp + (p1.y + p2.y) / 2.0

        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            let dot = ux * vx + uy * vy
            let mag = sqrt((ux * ux + uy * uy) * (vx * vx + vy * vy))
            let clamped = max(-1.0, min(1.0, mag == 0 ? 1.0 : dot / mag))
            let sign: CGFloat = (ux * vy - uy * vx) < 0 ? -1.0 : 1.0
            return sign * acos(clamped)
        }

        let theta1 = angle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
        var dTheta = angle((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
        if !sweepFlag && dTheta > 0 { dTheta -= 2 * .pi }
        if sweepFlag && dTheta < 0 { dTheta += 2 * .pi }

        let segments = max(1, Int(ceil(abs(dTheta) / (.pi / 2.0))))
        let delta = dTheta / CGFloat(segments)
        let alpha = (4.0 / 3.0) * tan(delta / 4.0)

        for seg in 0..<segments {
            let t1 = theta1 + CGFloat(seg) * delta
            let t2 = t1 + delta
            let cos1 = cos(t1), sin1 = sin(t1)
            let cos2 = cos(t2), sin2 = sin(t2)

            let e1x = cos1 - alpha * sin1
            let e1y = sin1 + alpha * cos1
            let e2x = cos2 + alpha * sin2
            let e2y = sin2 - alpha * cos2

            func mapPoint(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                let sx = rx * x
                let sy = ry * y
                return CGPoint(
                    x: cosPhi * sx - sinPhi * sy + cx,
                    y: sinPhi * sx + cosPhi * sy + cy
                )
            }

            path.addCurve(
                to: mapPoint(cos2, sin2),
                control1: mapPoint(e1x, e1y),
                control2: mapPoint(e2x, e2y)
            )
        }
    }
}
