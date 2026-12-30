import Foundation

/// Reads, clears, and prunes Sparkle's skipped-version `UserDefaults` keys
/// without importing Sparkle in UI or test targets.
public enum SkippedUpdate {
    public static let minorVersionKey = "SUSkippedVersion"
    public static let majorVersionKey = "SUSkippedMajorVersion"
    public static let majorSubreleaseVersionKey = "SUSkippedMajorSubreleaseVersion"
    public static let sparkleKeys = [minorVersionKey, majorVersionKey, majorSubreleaseVersionKey]

    /// Friendly display version label (e.g. "0.4.0") so Settings doesn't show raw build numbers.
    public static let displayVersionKey = "skippedUpdateDisplayVersion"

    public static func isSkipping(in defaults: UserDefaults) -> Bool {
        sparkleKeys.contains { nonEmpty(defaults.string(forKey: $0)) != nil }
    }

    public static func skippedBuild(in defaults: UserDefaults) -> String? {
        nonEmpty(defaults.string(forKey: minorVersionKey))
            ?? nonEmpty(defaults.string(forKey: majorSubreleaseVersionKey))
    }

    public static func label(in defaults: UserDefaults) -> String? {
        guard isSkipping(in: defaults) else { return nil }
        guard let build = skippedBuild(in: defaults) else { return "a major upgrade" }
        if let stored = defaults.dictionary(forKey: displayVersionKey),
           stored["build"] as? String == build,
           let version = nonEmpty(stored["version"] as? String) {
            return version
        }
        return "build \(build)"
    }

    public static func rememberDisplayVersion(_ version: String, forBuild build: String, in defaults: UserDefaults) {
        defaults.set(["build": build, "version": version], forKey: displayVersionKey)
    }

    public static func clear(in defaults: UserDefaults) {
        for key in sparkleKeys + [displayVersionKey] { defaults.removeObject(forKey: key) }
    }

    /// Call on launch: forgets a skip once the app has updated past it.
    public static func dropReachedSkip(in defaults: UserDefaults, isNewer: (String) -> Bool) {
        if let build = nonEmpty(defaults.string(forKey: minorVersionKey)), !isNewer(build) {
            defaults.removeObject(forKey: minorVersionKey)
        }
        if let build = nonEmpty(defaults.string(forKey: majorSubreleaseVersionKey)), !isNewer(build) {
            defaults.removeObject(forKey: majorSubreleaseVersionKey)
            defaults.removeObject(forKey: majorVersionKey)
        }
        if !isSkipping(in: defaults) { defaults.removeObject(forKey: displayVersionKey) }
    }

    private static func nonEmpty(_ string: String?) -> String? {
        guard let string, !string.isEmpty else { return nil }
        return string
    }
}
