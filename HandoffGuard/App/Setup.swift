import AppKit

/// One admin prompt installs a global LaunchAgent, so HandoffGuard runs in every user's session.
enum Setup {
    static let label = "io.github.alexdonh.handoffguard"
    static let appPath = "/Applications/Handoff Guard.app"
    static var isInstalled: Bool { FileManager.default.fileExists(atPath: "/Library/LaunchAgents/\(label).plist") }
    /// Started by our LaunchAgent (its EnvironmentVariables), not from Finder.
    static var isAgent: Bool { ProcessInfo.processInfo.environment["HANDOFFGUARD_AGENT"] == "1" }

    /// First run. false: not set up, quit.
    static func offerInstall() -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        guard Bundle.main.bundlePath == appPath else {
            alert(String(localized: "Move Handoff Guard to Applications"),
                  String(localized: "Drag Handoff Guard to the Applications folder, then open it from there."), buttons: [String(localized: "Quit")])
            return false
        }
        let choice = alert(String(localized: "Set up Handoff Guard for all users?"),
                           String(localized: "Handoff Guard has to run in every user's session on this Mac. Setup asks for an administrator password once and covers every user, now and later."),
                           buttons: [String(localized: "Set Up"), String(localized: "Quit")])
        return choice == .alertFirstButtonReturn && runAsAdmin("install")
    }

    static func confirmUninstall() {
        NSApp.activate(ignoringOtherApps: true)
        let choice = alert(String(localized: "Uninstall Handoff Guard?"),
                           String(localized: "Puts every user's Handoff setting back, then removes Handoff Guard from this Mac."),
                           buttons: [String(localized: "Uninstall"), String(localized: "Cancel")])
        if choice == .alertFirstButtonReturn, runAsAdmin("uninstall") { NSApp.terminate(nil) }
    }

    /// Runs a bundled script as root behind the standard admin prompt. false if cancelled or failed.
    private static func runAsAdmin(_ script: String) -> Bool {
        guard let path = Bundle.main.path(forResource: script, ofType: "sh") else { return false }
        var error: NSDictionary?
        NSAppleScript(source: "do shell script \"/bin/bash \" & quoted form of \"\(path)\" with administrator privileges")?
            .executeAndReturnError(&error)
        guard let error else {
            Log.session.info("\(script, privacy: .public) done")
            return true
        }
        if error[NSAppleScript.errorNumber] as? Int != -128 {   // -128: the user cancelled
            Log.session.error("\(script, privacy: .public) failed: \(error, privacy: .public)")
            alert(String(localized: "Something went wrong"), error[NSAppleScript.errorMessage] as? String ?? "", buttons: ["OK"])
        }
        return false
    }

    @discardableResult
    private static func alert(_ title: String, _ text: String, buttons: [String]) -> NSApplication.ModalResponse {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        buttons.forEach { a.addButton(withTitle: $0) }
        return a.runModal()
    }
}
