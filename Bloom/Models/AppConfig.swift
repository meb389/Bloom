import Foundation

/// Values to fill in before release.
enum AppConfig {
    // TODO: Replace with your real address before shipping. Thumbs-down feedback is emailed here.
    static let developerEmail = "feedback@example.com"

    // TODO: Set to the app's Apple ID (the digits in its apps.apple.com link) once it exists in App Store Connect.
    // While nil, thumbs up shows Apple's built-in rating pop-up instead of opening the App Store review page.
    static let appStoreID: String? = nil

    static var appStoreReviewURL: URL? {
        appStoreID.flatMap { URL(string: "https://apps.apple.com/app/id\($0)?action=write-review") }
    }
}

/// Remembers how many times the app has been opened, and whether we've asked for a rating.
enum LaunchTracker {
    private static let launchCountKey = "launchCount"
    private static let ratingPromptShownKey = "ratingPromptShown"
    private static var countedThisLaunch = false

    /// The rating prompt appears on this open (and only once ever).
    static let promptOnLaunch = 2

    static var launchCount: Int { UserDefaults.standard.integer(forKey: launchCountKey) }

    /// Call once per app launch.
    static func recordLaunch() {
        guard !countedThisLaunch else { return }
        countedThisLaunch = true
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-resetRatingPrompt") {
            UserDefaults.standard.removeObject(forKey: launchCountKey)
            UserDefaults.standard.removeObject(forKey: ratingPromptShownKey)
        }
        #endif
        UserDefaults.standard.set(launchCount + 1, forKey: launchCountKey)
    }

    static var shouldShowRatingPrompt: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-forceRatingPrompt") { return true }
        #endif
        return launchCount >= promptOnLaunch && !UserDefaults.standard.bool(forKey: ratingPromptShownKey)
    }

    static func markRatingPromptShown() {
        UserDefaults.standard.set(true, forKey: ratingPromptShownKey)
    }
}
