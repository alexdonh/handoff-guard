import AppKit

/// Optional menu bar icon. The menu is built only when opened; no status item at all while hidden.
final class StatusMenu: NSObject, NSMenuDelegate {
    private enum Icon: String {
        case active = "StatusActive", paused = "StatusPaused", warning = "StatusWarning"
    }

    private let guardian: Guardian
    private let defaults = UserDefaults.standard
    private var item: NSStatusItem?

    init(guardian: Guardian) {
        self.guardian = guardian
        super.init()
        if !defaults.bool(forKey: StateStore.Key.iconHidden) { show() }
    }

    func show() {
        defaults.set(false, forKey: StateStore.Key.iconHidden)
        guard item == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        self.item = item
        refresh()
    }

    private func hide() {
        defaults.set(true, forKey: StateStore.Key.iconHidden)
        item.map(NSStatusBar.system.removeStatusItem)
        item = nil
    }

    /// Call on state changes only; never on a timer.
    func refresh() {
        guard let button = item?.button else { return }
        let icon: Icon = guardian.store.paused ? .paused : (needsAttention ? .warning : .active)
        guard let image = NSImage(named: icon.rawValue) else { return }
        image.isTemplate = true
        image.size = NSSize(width: 18, height: 18)
        button.image = image
        button.setAccessibilityLabel("HandoffGuard: \(statusLine)")
    }

    private var needsAttention: Bool {
        guardian.availability != .ok || HandoffPrefs.clipboardSharing == false
    }

    private var statusLine: String {
        if guardian.store.paused { return String(localized: "Paused") }
        switch guardian.availability {
        case .managed: return String(localized: "Managed by your organization")
        case .unsupported: return String(localized: "Unsupported on this macOS")
        case .ok: break
        }
        if guardian.store.state != .active { return String(localized: "Handoff: off while another user is on screen") }
        return String(localized: "Handoff: active for \(NSFullUserName())")
    }

    // MARK: NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let status = NSMenuItem(title: statusLine, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(.separator())

        let repair = item(String(localized: "Repair Handoff Now"), #selector(repair), symbol: "arrow.clockwise")
        repair.toolTip = String(localized: "Restarts Handoff for you without a reboot. If only iPhone to Mac fails, restart the iPhone.")
        menu.addItem(repair)
        if HandoffPrefs.clipboardSharing == false {
            menu.addItem(item(String(localized: "Turn On Clipboard Sharing"), #selector(enableClipboard), symbol: "doc.on.clipboard"))
        }
        let paused = guardian.store.paused
        menu.addItem(item(paused ? String(localized: "Resume Protection") : String(localized: "Pause Protection"),
                          #selector(togglePause), symbol: "pause.circle"))
        menu.addItem(item(String(localized: "Hide Menu Bar Icon"), #selector(hideIcon)))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "About HandoffGuard"), #selector(about)))
        menu.addItem(item(String(localized: "Uninstall HandoffGuard…"), #selector(uninstall)))
        menu.addItem(item(String(localized: "Quit for This Session"), #selector(quit), symbol: "power"))
    }

    private func item(_ title: String, _ action: Selector, symbol: String? = nil) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.target = self
        i.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
        return i
    }

    // MARK: actions

    @objc private func repair() {
        Log.guardian.info("repair")
        guardian.repair()
    }

    @objc private func enableClipboard() {
        Log.guardian.info("clipboard sharing turned on")
        HandoffPrefs.enableClipboardSharing()
        refresh()
    }

    @objc private func togglePause() {
        if guardian.store.paused {
            guardian.resume(onConsole: SessionMonitor.isOnConsole)
        } else {
            guardian.pause()
        }
        Log.guardian.info("paused: \(self.guardian.store.paused)")
        refresh()
    }

    @objc private func hideIcon() { hide() }

    @objc private func about() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func uninstall() { Setup.confirmUninstall() }

    /// A clean exit: launchd doesn't relaunch it until the next login.
    @objc private func quit() { NSApp.terminate(nil) }
}
