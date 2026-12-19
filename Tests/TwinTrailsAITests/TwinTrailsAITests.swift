import Testing
@testable import TwinTrailsAI

@Suite("TwinTrailsAI Smoke Tests")
struct TwinTrailsAISmokeTests {
    @Test func moduleVersionIsNonEmpty() {
        #expect(!TwinTrailsAIModule.version.isEmpty)
    }
}
