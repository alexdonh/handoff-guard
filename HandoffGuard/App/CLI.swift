import Foundation

/// Same binary, for scripts and tests. Exits 0 so launchd and the uninstaller don't treat it as a crash.
enum CLI {
    static let usage = "usage: HandoffGuard [--status | --reconcile | --restore-and-exit]"

    /// nil: not a CLI mode, run the agent.
    static func run(_ args: [String]) -> Int32? {
        guard let mode = args.first, mode.hasPrefix("--") else { return nil }
        let guardian = Guardian(prefs: HandoffPrefs(), services: ServiceControl(), store: StateStore())
        switch mode {
        case "--status":
            break
        case "--reconcile":
            guardian.reconcile(onConsole: SessionMonitor.isOnConsole)
        case "--restore-and-exit":
            guardian.pause()   // restores first if yielded; paused so a still-running agent leaves it alone
        default:
            FileHandle.standardError.write(Data((usage + "\n").utf8))
            return 64
        }
        printStatus(guardian)
        return 0
    }

    private static func printStatus(_ guardian: Guardian) {
        func json(_ v: PrefValue?) -> Any {
            switch v {
            case .bool(let b): b
            case .missing: "missing"
            case nil: "unrecognized"
            }
        }
        var keys: [String: Any] = [:]
        for key in Guardian.keys { keys[key] = json(guardian.prefs.read(key)) }
        let others = ServiceControl().pids(named: ["HandoffGuard"]).filter { $0 != getpid() }
        let status: [String: Any] = [
            "version": Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "unknown",
            "user": NSUserName(),
            "onConsole": SessionMonitor.isOnConsole,
            "state": guardian.store.state.rawValue,
            "paused": guardian.store.paused,
            "availability": String(describing: guardian.availability),
            "keys": keys,
            "snapshot": guardian.store.snapshot?.mapValues(json) ?? NSNull(),
            "clipboardSharing": HandoffPrefs.clipboardSharing.map { $0 as Any } ?? "missing",
            // Not running in a GUI session usually means it's off in Login Items & Extensions.
            "agentRunning": !others.isEmpty,
        ]
        let data = (try? JSONSerialization.data(withJSONObject: status, options: [.prettyPrinted, .sortedKeys])) ?? Data()
        FileHandle.standardOutput.write(data + Data("\n".utf8))
    }
}
