import Foundation

nonisolated enum GuardState: String, Codable, Sendable {
    case active, yielding, yielded
}

protocol StateStoreProtocol: AnyObject {
    var state: GuardState { get set }
    /// The user's Handoff values from before the last yield.
    var snapshot: [String: PrefValue]? { get set }
    var paused: Bool { get set }
}

/// Our own defaults domain, so a crash or reboot can't lose the user's setting.
final class StateStore: StateStoreProtocol {
    enum Key {
        static let state = "state"
        static let snapshot = "snapshot"
        static let paused = "paused"
        static let iconHidden = "iconHidden"
    }

    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var state: GuardState {
        get { defaults.string(forKey: Key.state).flatMap(GuardState.init) ?? .active }
        // Flushed: `.yielding` must be on disk before any Handoff key changes.
        set { defaults.set(newValue.rawValue, forKey: Key.state); defaults.synchronize() }
    }

    var snapshot: [String: PrefValue]? {
        get { defaults.data(forKey: Key.snapshot).flatMap { try? JSONDecoder().decode([String: PrefValue].self, from: $0) } }
        set { defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: Key.snapshot); defaults.synchronize() }
    }

    var paused: Bool {
        get { defaults.bool(forKey: Key.paused) }
        set { defaults.set(newValue, forKey: Key.paused) }
    }
}
