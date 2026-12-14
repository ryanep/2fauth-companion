import Foundation

enum TransportPolicy: String, CaseIterable {
    case secureOnly
    case allowHTTP
}

enum TransportURLValidationError: Error, Equatable {
    case invalid
    case insecureSchemeNotAllowed
}

enum TransportURLValidator {
    static func allowsRedirect(from source: URL, to destination: URL) -> Bool {
        if destination.scheme?.lowercased() == "https" { return true }
        return source.scheme?.lowercased() == "http" && destination.scheme?.lowercased() == "http"
            && source.host?.lowercased() == destination.host?.lowercased()
            && (source.port ?? 80) == (destination.port ?? 80)
    }

    static func validateBaseURL(
        _ input: String,
        policy: TransportPolicy
    ) -> Result<URL, TransportURLValidationError> {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, var components = URLComponents(string: value),
            let scheme = components.scheme?.lowercased(), let host = components.host, !host.isEmpty
        else {
            return .failure(.invalid)
        }

        components.scheme = scheme

        switch scheme {
        case "https":
            guard let url = components.url else {
                return .failure(.invalid)
            }
            return .success(url)
        case "http":
            guard policy == .allowHTTP else {
                return .failure(.insecureSchemeNotAllowed)
            }
            guard let url = components.url else {
                return .failure(.invalid)
            }
            return .success(url)
        default:
            return .failure(.invalid)
        }
    }
}

protocol AppConfigStore {
    var baseURLString: String? { get set }
    var requiresRelogin: Bool { get set }
    var hasPendingWatchClear: Bool { get set }
    var autoLockTimeoutSeconds: Int { get set }
    var lastSuccessfulSyncAt: Date? { get set }
    var transportPolicy: TransportPolicy { get set }
    var sessionRevision: Int { get set }
    var showsAccountIcons: Bool { get set }
    var groupsOTPCodes: Bool { get set }
}

extension AppConfigStore {
    func validateLoginURL(
        _ input: String, confirmedHTTPServer: String? = nil
    ) -> Result<URL, TransportURLValidationError> {
        let isSavedServer = input.trimmingCharacters(in: .whitespacesAndNewlines) == baseURLString
        let allowsHTTP = confirmedHTTPServer == input || (isSavedServer && transportPolicy == .allowHTTP)
        return TransportURLValidator.validateBaseURL(input, policy: allowsHTTP ? .allowHTTP : .secureOnly)
    }
}
