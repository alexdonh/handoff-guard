import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    let guardian = Guardian(prefs: HandoffPrefs(), services: ServiceControl(), store: StateStore())
    private var monitor: SessionMonitor?
    private var statusMenu: StatusMenu?
    private var updater: UpdaterController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard ensureSingleInstance() else { return }
        if !Setup.isAgent && !Setup.isInstalled {
            // Set up or not, this copy quits: the LaunchAgent's copy takes over in every session.
            _ = Setup.offerInstall()
            NSApp.terminate(nil)
            return
        }
        switch guardian.availability {
        case .ok: break
        case .managed: Log.guardian.info("Handoff is managed by a profile; not changing it")
        case .unsupported: Log.guardian.error("Handoff keys aren't booleans on this macOS; not changing them")
        }
        monitor = SessionMonitor { [weak self] in self?.reconcile() }
        reconcile()
        let updater = UpdaterController()
        self.updater = updater
        statusMenu = StatusMenu(guardian: guardian, updater: updater)
    }

    /// Opening the app again from Finder brings a hidden icon back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusMenu?.show()
        return false
    }

    func reconcile() {
        let start = ContinuousClock.now
        guard let action = guardian.reconcile(onConsole: SessionMonitor.isOnConsole) else { return }
        let ms = (ContinuousClock.now - start) / .milliseconds(1)
        Log.session.info("\(String(describing: action), privacy: .public) in \(ms, format: .fixed(precision: 1)) ms")
        statusMenu?.refresh()
        checkServicesCameBack()
    }

    /// launchd relaunches the services on demand; log once if that ever stops being true.
    private func checkServicesCameBack() {
        Task {
            try? await Task.sleep(for: .seconds(3))
            if ServiceControl().pids(named: Set(Guardian.restartList)).count < Guardian.restartList.count {
                Log.guardian.error("not every restarted service came back after 3 s")
            }
        }
    }

    /// Never two guardians in one session. The LaunchAgent's copy wins; any other copy exits 0,
    /// which launchd's KeepAlive (crashes only) doesn't relaunch.
    private func ensureSingleInstance() -> Bool {
        let current = ProcessInfo.processInfo.processIdentifier
        let others = NSWorkspace.shared.runningApplications.filter {
            $0.bundleIdentifier == Bundle.main.bundleIdentifier && $0.processIdentifier != current
        }
        if others.isEmpty { return true }
        if Setup.isAgent {
            others.forEach { $0.terminate() }
            return true
        }
        NSApp.terminate(nil)
        return false
    }
}
