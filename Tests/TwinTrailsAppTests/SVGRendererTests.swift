import CoreGraphics
import Testing
@testable import TwinTrailsUI

@Suite("SVG Renderer Tests")
struct SVGRendererTests {
    @Test func parsesGeometricPrimitivesGradientsPathsAndTransforms() throws {
        let sample = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
          <defs>
            <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
              <stop offset="0%" stop-color="#4A3B7A" />
              <stop offset="100%" stop-color="#2B7A57" stop-opacity="0.8" />
            </linearGradient>
          </defs>
          <rect x="0" y="0" width="100" height="100" rx="8" fill="url(#bg)" />
          <g transform="translate(10,10) scale(0.8)">
            <circle cx="40" cy="40" r="20" fill="#FFF8EC" stroke="#222222" stroke-width="2" />
            <path d="M 10 10 L 30 10 C 40 10 40 30 30 30 A 10 10 0 0 1 10 30 Z" fill="#E0642B" />
            <polygon points="50,5 60,25 40,25" fill="#D4A438" />
            <text x="50" y="90" font-size="12" font-weight="bold" text-anchor="middle" fill="#FFFFFF">TT</text>
          </g>
        </svg>
        """
        let doc = try SVGParser.parse(string: sample)
        #expect(doc.viewBox == CGRect(x: 0, y: 0, width: 100, height: 100))
        #expect(doc.gradients["bg"]?.stops.count == 2)
        #expect(doc.nodes.count == 2)
        #expect(!doc.isEmpty)

        // Render into an offscreen CGContext to ensure drawing executes cleanly without crashes
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(
            data: nil,
            width: 100,
            height: 100,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        #expect(ctx != nil)
        if let ctx {
            SVGCGContextRenderer.draw(doc, in: ctx, rect: CGRect(x: 0, y: 0, width: 100, height: 100))
        }
    }

    @Test func pathParserProducesNonEmptyBoundingBoxForArcsAndBeziers() {
        let path = SVGPathParser.cgPath(from: "M 0 0 L 50 0 Q 75 25 50 50 T 50 100 A 25 25 0 0 1 0 75 Z")
        let bounds = path.boundingBoxOfPath
        #expect(bounds.width > 40)
        #expect(bounds.height > 70)
    }
}
