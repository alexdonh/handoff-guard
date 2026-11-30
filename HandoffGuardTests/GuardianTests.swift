import Foundation
import Testing

final class FakePrefs: HandoffPrefsProtocol {
    var values: [String: Bool]
    var nonBool: Set<String> = []
    var forced: Set<String> = []
    var calls: [String] = []
    init(_ values: [String: Bool] = [:]) { self.values = values }

    func read(_ key: String) -> PrefValue? {
        calls.append("read")
        if nonBool.contains(key) { return nil }
        return values[key].map(PrefValue.bool) ?? .missing
    }
    func write(_ key: String, _ value: PrefValue) {
        calls.append("write")
        if case .bool(let b) = value { values[key] = b } else { values[key] = nil }
    }
    func isForced(_ key: String) -> Bool { forced.contains(key) }
    func synchronize() -> Bool { calls.append("sync"); return true }
}

final class FakeServices: ServiceControlProtocol {
    var restarts: [[String]] = []
    func restart(_ names: [String]) { restarts.append(names) }
}

final class FakeStore: StateStoreProtocol {
    var state = GuardState.active
    var snapshot: [String: PrefValue]?
    var paused = false
}

let adv = HandoffKeys.advertising, rcv = HandoffKeys.receiving
let handoffOn = [adv: true, rcv: true]

struct GuardianTests {
    let prefs: FakePrefs
    let services = FakeServices()
    let store = FakeStore()
    let guardian: Guardian

    init() { self.init(handoffOn) }
    init(_ values: [String: Bool]) {
        prefs = FakePrefs(values)
        guardian = Guardian(prefs: prefs, services: services, store: store)
    }

    @Test func onConsoleAndActiveDoesNothing() {
        #expect(guardian.reconcile(onConsole: true) == nil)
        #expect(prefs.values == handoffOn)
        #expect(services.restarts.isEmpty)
    }

    @Test func backgroundYields() {
        #expect(guardian.reconcile(onConsole: false) == .yielded)
        #expect(prefs.values == [adv: false, rcv: false])
        #expect(store.state == .yielded)
        #expect(store.snapshot == [adv: .bool(true), rcv: .bool(true)])
        #expect(services.restarts == [Guardian.restartList])
    }

    /// A long-running process caches other apps' preferences; a stale snapshot would undo the user's choice.
    @Test func freshPrefsBeforeSnapshotAndRestore() throws {
        guardian.reconcile(onConsole: false)
        let firstWrite = try #require(prefs.calls.firstIndex(of: "write"))
        #expect(prefs.calls[..<firstWrite].suffix(3) == ["sync", "read", "read"])
        prefs.calls = []
        guardian.reconcile(onConsole: true)
        #expect(prefs.calls.first == "sync")
    }

    @Test func yieldedInBackgroundDoesNothing() {
        guardian.reconcile(onConsole: false)
        #expect(guardian.reconcile(onConsole: false) == nil)
        #expect(store.snapshot == [adv: .bool(true), rcv: .bool(true)])
        #expect(services.restarts.count == 1)
    }

    @Test func returningRestores() {
        guardian.reconcile(onConsole: false)
        #expect(guardian.reconcile(onConsole: true) == .restored)
        #expect(prefs.values == handoffOn)
        #expect(store.state == .active)
        #expect(store.snapshot == nil)
        #expect(services.restarts.count == 2)
    }

    @Test func missingKeysAreRestoredAsMissing() {
        let t = GuardianTests([:])
        t.guardian.reconcile(onConsole: false)
        #expect(t.store.snapshot == [adv: .missing, rcv: .missing])
        #expect(t.prefs.values == [adv: false, rcv: false])
        t.guardian.reconcile(onConsole: true)
        #expect(t.prefs.values.isEmpty)
    }

    @Test func handoffOffOnPurposeStaysOff() {
        let off = [adv: false, rcv: false]
        let t = GuardianTests(off)
        for _ in 0..<5 {
            t.guardian.reconcile(onConsole: false)
            t.guardian.reconcile(onConsole: true)
        }
        #expect(t.prefs.values == off)
        #expect(t.store.state == .active)
    }

    @Test func crashMidYieldKeepsTheSnapshot() {
        store.state = .yielding
        store.snapshot = [adv: .bool(true), rcv: .bool(true)]
        prefs.values[adv] = false   // crashed after the first write

        #expect(guardian.reconcile(onConsole: false) == .yielded)
        #expect(store.snapshot == [adv: .bool(true), rcv: .bool(true)])
        #expect(prefs.values == [adv: false, rcv: false])

        guardian.reconcile(onConsole: true)
        #expect(prefs.values == handoffOn)
    }

    @Test func crashMidYieldThenBackOnConsoleRestores() {
        store.state = .yielding
        store.snapshot = [adv: .bool(true), rcv: .bool(false)]
        prefs.values = [adv: false, rcv: false]
        #expect(guardian.reconcile(onConsole: true) == .restored)
        #expect(prefs.values == [adv: true, rcv: false])
    }

    @Test func lostSnapshotRestoresSystemDefaults() {
        store.state = .yielded
        prefs.values = [adv: false, rcv: false]
        guardian.reconcile(onConsole: true)
        #expect(prefs.values.isEmpty)
        #expect(store.state == .active)
    }

    @Test func pausedDoesNothing() {
        store.paused = true
        #expect(guardian.reconcile(onConsole: false) == nil)
        #expect(prefs.values == handoffOn)
    }

    @Test func pauseRestoresFirst() {
        guardian.reconcile(onConsole: false)
        guardian.pause()
        #expect(prefs.values == handoffOn)
        #expect(store.state == .active)
        #expect(store.paused)
    }

    @Test func resumeReconciles() {
        guardian.pause()
        guardian.resume(onConsole: false)
        #expect(!store.paused)
        #expect(store.state == .yielded)
    }

    @Test func managedNeverWrites() {
        prefs.forced = [adv]
        #expect(guardian.availability == .managed)
        #expect(guardian.reconcile(onConsole: false) == nil)
        #expect(prefs.values == handoffOn)
        #expect(services.restarts.isEmpty)
    }

    @Test func unknownKeyTypeNeverWrites() {
        prefs.nonBool = [rcv]
        #expect(guardian.availability == .unsupported)
        #expect(guardian.reconcile(onConsole: false) == nil)
        #expect(prefs.values == handoffOn)
    }

    @Test func managedWhileYieldedStillRestores() {
        guardian.reconcile(onConsole: false)
        prefs.forced = [adv]
        #expect(guardian.reconcile(onConsole: true) == .restored)
        #expect(store.state == .active)
    }

    @Test func repairRestartsRapportdToo() {
        guardian.repair()
        #expect(services.restarts == [["useractivityd", "sharingd", "rapportd"]])
    }

    @Test(arguments: [true, false], [GuardState.active, .yielding, .yielded])
    func everyStateEndsWhereTheConsoleSays(onConsole: Bool, state: GuardState) {
        store.state = state
        store.snapshot = state == .active ? nil : [adv: .bool(true), rcv: .bool(true)]
        guardian.reconcile(onConsole: onConsole)
        #expect(store.state == (onConsole ? .active : .yielded))
        #expect(guardian.reconcile(onConsole: onConsole) == nil)
    }
}

struct StateStoreTests {
    @Test func roundTripsToDefaults() throws {
        // One fixed suite: cfprefsd leaves the file behind, so a unique name per run piles them up.
        let suite = "io.github.alexdonh.handoffguard.tests"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = StateStore(defaults: defaults)
        #expect(store.state == .active)
        #expect(store.snapshot == nil)
        store.state = .yielding
        store.snapshot = [adv: .missing, rcv: .bool(false)]

        let reread = StateStore(defaults: defaults)
        #expect(reread.state == .yielding)
        #expect(reread.snapshot == [adv: .missing, rcv: .bool(false)])
        reread.snapshot = nil
        #expect(store.snapshot == nil)
    }
}
