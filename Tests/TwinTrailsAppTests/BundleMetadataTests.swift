import Foundation
import Testing

@Test func bundleAppScriptMetadataInvariants() throws {
    let packageRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
    let scriptURL = packageRoot.appendingPathComponent("scripts/bundle-app.sh")
    let script = try String(contentsOf: scriptURL, encoding: .utf8)

    // Standard bundle PkgInfo must be written and redundant InfoPlist.strings omitted
    #expect(script.contains("printf 'APPL????' > \"${CONTENTS_DIR}/PkgInfo\""))
    #expect(!script.contains("InfoPlist.strings"))

    // Extract and parse the Info.plist heredoc template as a real XML property list
    let startMarker = "cat > \"${CONTENTS_DIR}/Info.plist\" <<PLIST\n"
    let endMarker = "\nPLIST"
    let startRange = try #require(script.range(of: startMarker))
    let remainder = script[startRange.upperBound...]
    let endRange = try #require(remainder.range(of: endMarker))
    let rawPlist = String(remainder[..<endRange.lowerBound])
        .replacingOccurrences(of: "${APP_NAME}", with: "Twin Trails")
        .replacingOccurrences(of: "${EXEC_NAME}", with: "TwinTrailsApp")
        .replacingOccurrences(of: "${APP_VERSION}", with: "0.2.0")
        .replacingOccurrences(of: "${BUNDLE_ID}", with: "dev.psenger.TwinTrails")
        .replacingOccurrences(of: "${BUILD_NUMBER}", with: "42")
        .replacingOccurrences(of: "${BUILT_AT}", with: "21 Dec 2026 at 17:00")
        .replacingOccurrences(of: "${SPARKLE_FEED_URL}", with: "https://github.com/psenger/twin-trails/releases/latest/download/appcast.xml")
        .replacingOccurrences(of: "${SPARKLE_PUBLIC_ED_KEY}", with: "OehnNYBSfu5qETn95IzqjqhZAYkJ2DJvIwsC8Ej/TFM=")

    let data = try #require(rawPlist.data(using: .utf8))
    let plistObject = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
    let dict = try #require(plistObject as? [String: Any])

    #expect(dict["CFBundleDisplayName"] as? String == "Twin Trails")
    #expect(dict["CFBundleName"] as? String == "Twin Trails")
    #expect(dict["CFBundleDevelopmentRegion"] as? String == "en")
    #expect(dict["CFBundlePackageType"] as? String == "APPL")
    #expect(dict["CFBundleSignature"] as? String == "????")
    #expect(dict["LSApplicationCategoryType"] as? String == "public.app-category.games")
    #expect(dict["CFBundleSupportedPlatforms"] as? [String] == ["MacOSX"])

    // Sparkle 2 auto-update defaults
    #expect(dict["SUEnableAutomaticChecks"] as? Bool == true)
    #expect(dict["SUAutomaticallyUpdate"] as? Bool == true)
    #expect(dict["SUFeedURL"] as? String == "https://github.com/psenger/twin-trails/releases/latest/download/appcast.xml")
    #expect(dict["SUPublicEDKey"] as? String == "OehnNYBSfu5qETn95IzqjqhZAYkJ2DJvIwsC8Ej/TFM=")

    // Monotonic commit-count build number in bundle-app.sh
    #expect(script.contains("git -C \"${ROOT_DIR}\" rev-list --count HEAD"))

    // Keep Info.plist minimal and aligned with saltmarsh-isles and spanning-the-stars.
    // Omit extra Spotlight keys that are not used by the working bundles.
    #expect(dict["MDItemKeywords"] == nil)
    #expect(dict["CFBundleAlternateNames"] == nil)
    #expect(dict["CFBundleSpokenName"] == nil)
    #expect(dict["CFBundleGetInfoString"] == nil)

    // Do not set LSHasLocalizedDisplayName or CFBundleLocalizations without multi-locale strings;
    // it causes Launch Services to drop "en" from localizedNames.
    #expect(dict["LSHasLocalizedDisplayName"] == nil)
    #expect(dict["CFBundleLocalizations"] == nil)
}
