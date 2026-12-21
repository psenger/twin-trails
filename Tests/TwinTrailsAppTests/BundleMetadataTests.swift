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
        .replacingOccurrences(of: "${BUILD_NUMBER}", with: "20261221.1700")
        .replacingOccurrences(of: "${BUILT_AT}", with: "21 Dec 2026 at 17:00")

    let data = try #require(rawPlist.data(using: .utf8))
    let plistObject = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
    let dict = try #require(plistObject as? [String: Any])

    #expect(dict["CFBundleDisplayName"] as? String == "Twin Trails")
    #expect(dict["CFBundleName"] as? String == "Twin Trails")
    #expect(dict["CFBundleDevelopmentRegion"] as? String == "en")
    #expect(dict["CFBundlePackageType"] as? String == "APPL")
    #expect(dict["CFBundleSignature"] as? String == "????")
    #expect(dict["LSApplicationCategoryType"] as? String == "public.app-category.board-games")
    #expect(dict["CFBundleSupportedPlatforms"] as? [String] == ["MacOSX"])

    // Alternate names allow searching without spaces ("TwinTrails")
    let alternateNames = try #require(dict["CFBundleAlternateNames"] as? [String])
    #expect(alternateNames.contains("TwinTrails"))

    // Do not set LSHasLocalizedDisplayName or CFBundleLocalizations without multi-locale strings;
    // it causes Launch Services to drop "en" from localizedNames.
    #expect(dict["LSHasLocalizedDisplayName"] == nil)
    #expect(dict["CFBundleLocalizations"] == nil)

    // Application.mdimporter splits MDItemKeywords strictly on ',' (not ', ').
    let keywordsValue = try #require(dict["MDItemKeywords"] as? String)
    #expect(!keywordsValue.contains(", "), "MDItemKeywords must not contain spaces after commas: \(keywordsValue)")
    #expect(!keywordsValue.contains(" ,"), "MDItemKeywords must not contain spaces before commas: \(keywordsValue)")
    let tokens = keywordsValue.split(separator: ",").map(String.init)
    #expect(tokens.contains("Twin Trails"))
    #expect(tokens.contains("TwinTrails"))
    #expect(tokens.contains("Board Game"))
}
