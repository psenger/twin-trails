import Foundation
import Testing
@testable import TwinTrailsUI

@Suite("Sparkle Update Model Tests")
struct SparkleUpdateModelTests {
    @Test func availableUpdatePrefersMostSpecificReleaseURL() {
        let info = URL(string: "https://example.com/info")!
        let full = URL(string: "https://example.com/full")!
        let notes = URL(string: "https://example.com/notes")!

        #expect(AvailableUpdate.releaseURL(info: info, fullReleaseNotes: full, releaseNotes: notes) == info)
        #expect(AvailableUpdate.releaseURL(info: nil, fullReleaseNotes: full, releaseNotes: notes) == full)
        #expect(AvailableUpdate.releaseURL(info: nil, fullReleaseNotes: nil, releaseNotes: notes) == notes)
        #expect(
            AvailableUpdate.releaseURL(info: nil, fullReleaseNotes: nil, releaseNotes: nil)
                == AvailableUpdate.releasesIndexURL
        )
    }

    @Test func availableUpdateSummarizesMarkdownHTMLAndPlainText() {
        let md = """
        ## [0.4.0]
        <!-- comment -->
        Intro paragraph.

        - **Sparkle auto-updates.** Users get silent background updates.
        - Second bullet.
        """
        #expect(AvailableUpdate.summary(of: md, format: .markdown) == "Sparkle auto-updates.")

        let html = "<h2>0.4.0</h2><p>Fixed &amp; polished <b>Spotlight</b>&nbsp;indexing.</p>"
        #expect(AvailableUpdate.summary(of: html, format: .html) == "Fixed & polished Spotlight indexing.")

        let plain = "\n\nFirst line\nof notes.\n\nSecond paragraph."
        #expect(AvailableUpdate.summary(of: plain, format: .plainText) == "First line of notes.")

        #expect(AvailableUpdate.summary(of: "   <!-- empty -->  ", format: .markdown) == AvailableUpdate.fallbackSummary)
    }

    @Test func skippedUpdateReadsLabelsClearsAndDropsReachedSkips() {
        let suiteName = "dev.psenger.TwinTrails.tests.skipped.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        #expect(!SkippedUpdate.isSkipping(in: defaults))
        #expect(SkippedUpdate.label(in: defaults) == nil)

        defaults.set("120", forKey: SkippedUpdate.minorVersionKey)
        #expect(SkippedUpdate.isSkipping(in: defaults))
        #expect(SkippedUpdate.skippedBuild(in: defaults) == "120")
        #expect(SkippedUpdate.label(in: defaults) == "build 120")

        SkippedUpdate.rememberDisplayVersion("0.4.0", forBuild: "120", in: defaults)
        #expect(SkippedUpdate.label(in: defaults) == "0.4.0")

        // Reaching build 120 should drop the skip and display label
        SkippedUpdate.dropReachedSkip(in: defaults) { build in Int(build)! > 120 }
        #expect(!SkippedUpdate.isSkipping(in: defaults))
        #expect(SkippedUpdate.label(in: defaults) == nil)

        // Major version skip label & clear
        defaults.set("2", forKey: SkippedUpdate.majorVersionKey)
        #expect(SkippedUpdate.label(in: defaults) == "a major upgrade")
        SkippedUpdate.clear(in: defaults)
        #expect(!SkippedUpdate.isSkipping(in: defaults))
    }
}
