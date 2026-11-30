import Foundation

/// Makes sure only the session at the screen takes part in Handoff.
/// `reconcile` is idempotent: it ignores which event arrived and moves to match the current truth.
final class Guardian {
    enum Availability: Equatable { case ok, managed, unsupported }
    enum Action: Equatable { case yielded, restored }

    static let keys = [HandoffKeys.advertising, HandoffKeys.receiving]
    static let restartList = ["useractivityd", "sharingd"]
    static let repairList = ["useractivityd", "sharingd", "rapportd"]

    let prefs: HandoffPrefsProtocol
    let services: ServiceControlProtocol
    let store: StateStoreProtocol

    init(prefs: HandoffPrefsProtocol, services: ServiceControlProtocol, store: StateStoreProtocol) {
        self.prefs = prefs
        self.services = services
        self.store = store
    }

    /// A profile wins over us, and keys we don't recognise are never written.
    var availability: Availability {
        if Self.keys.contains(where: prefs.isForced) { return .managed }
        if Self.keys.contains(where: { prefs.read($0) == nil }) { return .unsupported }
        return .ok
    }

    @discardableResult
    func reconcile(onConsole: Bool) -> Action? {
        guard !store.paused else { return nil }
        switch (onConsole, store.state) {
        case (true, .yielded), (true, .yielding):
            restore()
            return .restored
        case (false, .active):
            guard availability == .ok else { return nil }
            yield()
            return .yielded
        case (false, .yielding):
            finishYield()   // crashed mid-yield: the snapshot is already saved, never take it again
            return .yielded
        default:
            return nil
        }
    }

    /// Restores first if yielded, so a paused user always has their own Handoff setting.
    func pause() {
        if store.state != .active { restore() }
        store.paused = true
    }

    func resume(onConsole: Bool) {
        store.paused = false
        reconcile(onConsole: onConsole)
    }

    /// Reboot-free reset of Handoff for this user.
    func repair() { services.restart(Self.repairList) }

    private func yield() {
        prefs.synchronize()   // drop this process's cached copy: the user may have toggled Handoff since launch
        var snapshot: [String: PrefValue] = [:]
        for key in Self.keys { snapshot[key] = prefs.read(key) ?? .missing }
        store.snapshot = snapshot
        store.state = .yielding
        finishYield()
    }

    private func finishYield() {
        for key in Self.keys { prefs.write(key, .bool(false)) }
        prefs.synchronize()
        services.restart(Self.restartList)
        store.state = .yielded
    }

    private func restore() {
        prefs.synchronize()
        let snapshot = store.snapshot
        if snapshot == nil { Log.guardian.error("no snapshot; restoring system defaults") }
        for key in Self.keys {
            if prefs.read(key) != .bool(false) { Log.guardian.warning("\(key, privacy: .public) changed while yielded") }
            prefs.write(key, snapshot?[key] ?? .missing)
        }
        prefs.synchronize()
        services.restart(Self.restartList)
        store.state = .active
        store.snapshot = nil
    }
}
