import Testing
@testable import TwinTrailsEngine

@Test func engineVersionExists() {
    #expect(!TwinTrailsEngineInfo.version.isEmpty)
}
