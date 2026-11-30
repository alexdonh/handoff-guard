import os

nonisolated enum Log {
    /// Fixed, not Bundle.main: CLI runs and tests must log under the same subsystem.
    static let subsystem = "io.github.alexdonh.handoffguard"
    static let guardian = Logger(subsystem: subsystem, category: "guardian")
    static let session = Logger(subsystem: subsystem, category: "session")
}
