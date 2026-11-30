import Foundation

/// A saved preference value. `missing` means the key was absent (system default), not `true`.
nonisolated enum PrefValue: Codable, Equatable, Sendable {
    case missing, bool(Bool)
}

nonisolated enum HandoffKeys {
    static let domain = "com.apple.coreservices.useractivityd"
    /// Per-host: what System Settings › General › AirDrop & Handoff › Allow Handoff writes.
    static let advertising = "ActivityAdvertisingAllowed"
    static let receiving = "ActivityReceivingAllowed"
    /// Per-user, any host. Reported flipping to 0 and silently breaking Universal Clipboard.
    static let clipboard = "ClipboardSharingEnabled"
}

protocol HandoffPrefsProtocol {
    /// nil when the key exists but isn't a boolean: renamed or retyped on this macOS.
    func read(_ key: String) -> PrefValue?
    func write(_ key: String, _ value: PrefValue)
    /// Set by a configuration profile (MDM).
    func isForced(_ key: String) -> Bool
    @discardableResult func synchronize() -> Bool
}

/// The Handoff keys for the current user and current host.
struct HandoffPrefs: HandoffPrefsProtocol {
    private let domain = HandoffKeys.domain as CFString

    func read(_ key: String) -> PrefValue? {
        guard let v = CFPreferencesCopyValue(key as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost) else {
            return .missing
        }
        return (v as? NSNumber).map { .bool($0.boolValue) }
    }

    func write(_ key: String, _ value: PrefValue) {
        var cf: CFPropertyList?   // nil deletes the key
        if case .bool(let b) = value { cf = b as NSNumber }
        CFPreferencesSetValue(key as CFString, cf, domain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
    }

    func isForced(_ key: String) -> Bool {
        CFPreferencesAppValueIsForced(key as CFString, domain)
    }

    @discardableResult func synchronize() -> Bool {
        CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
    }

    /// `ClipboardSharingEnabled`: nil when absent (default, on).
    static var clipboardSharing: Bool? {
        (CFPreferencesCopyValue(HandoffKeys.clipboard as CFString, HandoffKeys.domain as CFString,
                                kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? NSNumber)?.boolValue
    }

    static func enableClipboardSharing() {
        let domain = HandoffKeys.domain as CFString
        CFPreferencesSetValue(HandoffKeys.clipboard as CFString, true as NSNumber, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }
}
