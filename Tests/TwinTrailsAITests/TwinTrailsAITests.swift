import Testing
import TwinTrailsEngine
@testable import TwinTrailsAI

@Suite("TwinTrailsAI Smoke Tests")
struct TwinTrailsAISmokeTests {
    @Test func moduleVersionIsNonEmptyAndMatchesEngine() {
        #expect(!TwinTrailsAIModule.version.isEmpty)
        #expect(TwinTrailsAIModule.version == TwinTrailsEngineInfo.version)
    }
}
