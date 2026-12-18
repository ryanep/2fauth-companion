import XCTest

@testable import TwoFAuth

final class TransportURLValidatorTests: XCTestCase {
    func testOnlySavedHTTPConfigurationsHaveImplicitHTTPAccess() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = UserDefaultsAppConfigStore(defaults: defaults)
        XCTAssertEqual(store.transportPolicy, .secureOnly)
        store.baseURLString = "https://example.com"
        XCTAssertEqual(store.transportPolicy, .secureOnly)

        store.baseURLString = "http://example.com:8000/auth"
        let upgraded = UserDefaultsAppConfigStore(defaults: defaults)
        XCTAssertEqual(upgraded.transportPolicy, .allowHTTP)
        XCTAssertEqual(upgraded.baseURLString, "http://example.com:8000/auth")
        XCTAssertNoThrow(try upgraded.validateLoginURL("http://example.com:8000/auth").get())
        let other = "http://example.com:8001/auth"
        XCTAssertEqual(upgraded.validateLoginURL(other), .failure(.insecureSchemeNotAllowed))
        XCTAssertNoThrow(try upgraded.validateLoginURL(other, confirmedHTTPServer: other).get())
        XCTAssertEqual(upgraded.baseURLString, "http://example.com:8000/auth")
        upgraded.transportPolicy = .secureOnly
        XCTAssertEqual(upgraded.transportPolicy, .secureOnly)
    }

    func testRedirectsCannotIntroduceUnapprovedHTTP() throws {
        let secure = try XCTUnwrap(URL(string: "https://example.com"))
        let local = try XCTUnwrap(URL(string: "http://example.com"))
        let other = try XCTUnwrap(URL(string: "http://other.example.com"))
        XCTAssertFalse(TransportURLValidator.allowsRedirect(from: secure, to: local))
        XCTAssertFalse(TransportURLValidator.allowsRedirect(from: local, to: other))
        XCTAssertTrue(TransportURLValidator.allowsRedirect(from: local, to: local.appendingPathComponent("auth")))
        XCTAssertTrue(TransportURLValidator.allowsRedirect(from: local, to: secure))
    }

    func testValidateBaseURLAllowsHTTPSForSecureOnlyPolicy() {
        let result = TransportURLValidator.validateBaseURL("https://example.com", policy: .secureOnly)

        switch result {
        case .success(let url):
            XCTAssertEqual(url.scheme, "https")
        case .failure(let error):
            XCTFail("Expected success, got \(error)")
        }
    }

    func testValidateBaseURLAllowsHTTPForAllowHTTPPolicy() {
        let result = TransportURLValidator.validateBaseURL("http://example.com", policy: .allowHTTP)

        switch result {
        case .success(let url):
            XCTAssertEqual(url.scheme, "http")
        case .failure(let error):
            XCTFail("Expected success, got \(error)")
        }
    }

    func testValidateBaseURLRejectsHTTPForSecureOnlyPolicy() {
        let result = TransportURLValidator.validateBaseURL("http://example.com", policy: .secureOnly)

        XCTAssertEqual(result, .failure(.insecureSchemeNotAllowed))
    }

    func testValidateBaseURLRejectsInvalidURL() {
        let result = TransportURLValidator.validateBaseURL("not-a-url", policy: .allowHTTP)

        XCTAssertEqual(result, .failure(.invalid))
    }

    func testValidateBaseURLRejectsUnsupportedScheme() {
        let result = TransportURLValidator.validateBaseURL("ftp://example.com", policy: .allowHTTP)

        XCTAssertEqual(result, .failure(.invalid))
    }

    func testValidateBaseURLRejectsMissingHost() {
        let result = TransportURLValidator.validateBaseURL("https://", policy: .allowHTTP)

        XCTAssertEqual(result, .failure(.invalid))
    }
}
