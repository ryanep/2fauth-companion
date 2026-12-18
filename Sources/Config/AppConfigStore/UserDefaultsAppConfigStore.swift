import Foundation

final class UserDefaultsAppConfigStore: AppConfigStore {
    private enum Keys {
        static let baseURL = "config.baseURL"
        static let requiresRelogin = "config.requiresRelogin"
        static let hasPendingWatchClear = "config.hasPendingWatchClear"
        static let autoLockTimeoutSeconds = "config.autoLockTimeoutSeconds"
        static let lastSuccessfulSyncAt = "config.lastSuccessfulSyncAt"
        static let transportPolicy = "config.transportPolicy"
        static let sessionRevision = "config.sessionRevision"
        static let showsAccountIcons = "config.showsAccountIcons"
        static let groupsOTPCodes = "config.groupsOTPCodes"
    }

    static let backgroundSyncIntervalMinutes = 15
    static let defaultAutoLockTimeoutSeconds = 0
    static let autoLockTimeoutOptionsSeconds = [0, 30, 60, 300]

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var baseURLString: String? {
        get { defaults.string(forKey: Keys.baseURL) }
        set { defaults.set(newValue, forKey: Keys.baseURL) }
    }

    var requiresRelogin: Bool {
        get { defaults.bool(forKey: Keys.requiresRelogin) }
        set { defaults.set(newValue, forKey: Keys.requiresRelogin) }
    }

    var hasPendingWatchClear: Bool {
        get { defaults.bool(forKey: Keys.hasPendingWatchClear) }
        set { defaults.set(newValue, forKey: Keys.hasPendingWatchClear) }
    }

    var autoLockTimeoutSeconds: Int {
        get {
            let storedValue = defaults.integer(forKey: Keys.autoLockTimeoutSeconds)
            return Self.normalizeAutoLockTimeout(storedValue)
        }
        set {
            defaults.set(Self.normalizeAutoLockTimeout(newValue), forKey: Keys.autoLockTimeoutSeconds)
        }
    }

    var lastSuccessfulSyncAt: Date? {
        get { defaults.object(forKey: Keys.lastSuccessfulSyncAt) as? Date }
        set { defaults.set(newValue, forKey: Keys.lastSuccessfulSyncAt) }
    }

    var transportPolicy: TransportPolicy {
        get {
            if let rawValue = defaults.string(forKey: Keys.transportPolicy) {
                return TransportPolicy(rawValue: rawValue) ?? .secureOnly
            }
            // Older versions saved the server but had no explicit transport preference.
            guard let saved = baseURLString,
                case .success(let url) = TransportURLValidator.validateBaseURL(saved, policy: .allowHTTP),
                url.scheme == "http"
            else { return .secureOnly }
            return .allowHTTP
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.transportPolicy)
        }
    }

    var sessionRevision: Int {
        get { defaults.integer(forKey: Keys.sessionRevision) }
        set { defaults.set(newValue, forKey: Keys.sessionRevision) }
    }

    var showsAccountIcons: Bool {
        get {
            guard defaults.object(forKey: Keys.showsAccountIcons) != nil else {
                return true
            }
            return defaults.bool(forKey: Keys.showsAccountIcons)
        }
        set { defaults.set(newValue, forKey: Keys.showsAccountIcons) }
    }

    var groupsOTPCodes: Bool {
        get { defaults.bool(forKey: Keys.groupsOTPCodes) }
        set { defaults.set(newValue, forKey: Keys.groupsOTPCodes) }
    }

    static func normalizeAutoLockTimeout(_ value: Int) -> Int {
        guard autoLockTimeoutOptionsSeconds.contains(value) else {
            return defaultAutoLockTimeoutSeconds
        }
        return value
    }
}
