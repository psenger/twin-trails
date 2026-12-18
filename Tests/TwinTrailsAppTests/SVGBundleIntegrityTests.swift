import CoreGraphics
import Testing
@testable import TwinTrailsUI

@Suite("SVG Bundle Integrity Tests")
struct SVGBundleIntegrityTests {
    @Test func allBundledSVGAssetsExistParseAndRenderCleanly() throws {
        #expect(SVGAssetName.allCases.count == 40)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: 120,
            height: 120,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            Issue.record("Failed to create offscreen CGContext")
            return
        }

        for asset in SVGAssetName.allCases {
            let doc = try SVGBundleRegistry.shared.document(for: asset)
            #expect(!doc.isEmpty, "SVG asset \(asset.rawValue) must not be empty")
            #expect(doc.viewBox.width > 0 && doc.viewBox.height > 0, "SVG asset \(asset.rawValue) must have positive viewBox")
            SVGCGContextRenderer.draw(doc, in: ctx, rect: CGRect(x: 0, y: 0, width: 120, height: 120))
        }
    }
}
