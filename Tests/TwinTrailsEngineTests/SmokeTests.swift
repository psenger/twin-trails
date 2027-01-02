import Foundation
import Testing
@testable import TwinTrailsEngine

@Test func engineVersionExists() throws {
    let versionURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("VERSION")
    let expected = try String(contentsOf: versionURL, encoding: .utf8)
        .trimmingCharacters(in: .whitespacesAndNewlines)

    #expect(!TwinTrailsEngineInfo.version.isEmpty)
    #expect(TwinTrailsEngineInfo.version == expected)
}
