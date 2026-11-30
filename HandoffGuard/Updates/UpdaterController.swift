import Foundation
import Sparkle

/// Sparkle 2, checking the GitHub releases appcast once a day. Sparkle owns its own defaults keys
/// (SUEnableAutomaticChecks, SUAutomaticallyUpdate).
final class UpdaterController: NSObject, SPUUpdaterDelegate {
    /// False while Info.plist still has the placeholder key (dev builds): updater never starts.
    let isConfigured: Bool
    private var controller: SPUStandardUpdaterController?

    override init() {
        let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String ?? ""
        isConfigured = !key.isEmpty && !key.hasPrefix("REPLACE")
        super.init()
        guard isConfigured else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
    }

    func checkForUpdates() {
        controller?.checkForUpdates(nil)
    }

    // MARK: SPUUpdaterDelegate

    /// Every session runs a copy; only the one at the screen checks on schedule, so a user in the
    /// background never comes back to a pile of update alerts.
    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard updateCheck != .updatesInBackground || SessionMonitor.isOnConsole else {
            throw NSError(domain: "HandoffGuard", code: 1, userInfo: [NSLocalizedDescriptionKey: "Session is in the background"])
        }
    }
}
