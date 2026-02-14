import AppKit

enum BrowserBridge {
    /// Get the URL of the frontmost browser tab
    static func getFrontmostBrowserURL() -> URL? {
        // Try Safari first
        if let url = getURLFromBrowser("Safari", script: safariScript) {
            return url
        }

        // Try Chrome
        if let url = getURLFromBrowser("Google Chrome", script: chromeScript) {
            return url
        }

        // Try Arc
        if let url = getURLFromBrowser("Arc", script: arcScript) {
            return url
        }

        // Try Firefox (limited AppleScript support)
        if let url = getURLFromBrowser("Firefox", script: firefoxScript) {
            return url
        }

        return nil
    }

    /// Get the name of the frontmost browser application
    static func frontmostBrowserName() -> String? {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else { return nil }
        let browsers = ["Safari", "Google Chrome", "Arc", "Firefox", "Microsoft Edge", "Brave Browser"]
        return browsers.first { frontApp.localizedName == $0 }
    }

    // MARK: - Browser Scripts

    private static let safariScript = """
        tell application "Safari"
            get URL of current tab of front window
        end tell
    """

    private static let chromeScript = """
        tell application "Google Chrome"
            get URL of active tab of front window
        end tell
    """

    private static let arcScript = """
        tell application "Arc"
            get URL of active tab of front window
        end tell
    """

    private static let firefoxScript = """
        tell application "Firefox"
            activate
            delay 0.3
            tell application "System Events"
                keystroke "l" using command down
                delay 0.1
                keystroke "c" using command down
            end tell
        end tell
    """

    // MARK: - AppleScript Execution

    private static func getURLFromBrowser(_ browserName: String, script: String) -> URL? {
        // Check if the browser is running
        let runningApps = NSWorkspace.shared.runningApplications
        guard runningApps.contains(where: { $0.localizedName == browserName }) else {
            return nil
        }

        guard let appleScript = NSAppleScript(source: script) else { return nil }

        var error: NSDictionary?
        let result = appleScript.executeAndReturnError(&error)

        if error != nil {
            return nil
        }

        guard let urlString = result.stringValue else { return nil }
        return URL(string: urlString)
    }
}
