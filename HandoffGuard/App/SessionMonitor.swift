import AppKit

/// Coalesces Fast User Switching events into one `onChange`, 300 ms after the last one.
/// Lock, sleep and wake don't change the console owner, so they're not observed.
final class SessionMonitor {
    private var pending: Task<Void, Never>?
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
        let nc = NSWorkspace.shared.notificationCenter   // NOT NotificationCenter.default: never posted there
        for name in [NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.schedule() }
            }
        }
    }

    /// One-shot, no repeating timer.
    private func schedule() {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.onChange()
        }
    }

    /// Unknown counts as on console: restoring is the safe default.
    static var isOnConsole: Bool {
        guard let d = CGSessionCopyCurrentDictionary() as? [String: Any] else { return true }
        // kCGSessionOnConsoleKey is a CFSTR macro, not visible to Swift.
        return (d["kCGSSessionOnConsoleKey"] as? Bool) ?? true
    }
}
