#if DEBUG
    import SwiftData
    import SwiftUI

    @MainActor
    struct ScreenshotFixtures: APIClient {
        static let enabled = ProcessInfo.processInfo.environment["UI_TEST_SCREENSHOTS"] == "1"
        static let now = Date(timeIntervalSince1970: 1_797_241_268)

        static func makeSession() throws -> (ModelContainer, AppModel) {
            let container = try ModelContainer(
                for: AccountEntity.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
            let secrets = ScreenshotSecrets()
            let repository = DefaultAccountRepository(
                apiClient: ScreenshotFixtures(), cryptoStore: AESGCMCryptoStore(secretStore: secrets)
            )
            let model = AppModel(
                modelContext: container.mainContext,
                configStore: ScreenshotSettings(),
                secretStore: secrets,
                repository: repository,
                scheduleBackgroundRefresh: {},
                pushWatchSnapshot: {},
                clearWatchSnapshot: {},
                iconCache: AccountIconCache(
                    cacheDirectory: FileManager.default.temporaryDirectory.appendingPathComponent("demo-icons"))
            )
            return (container, model)
        }

        // Local symbols for fictional services, in the same order as the account IDs.
        static let services: [(name: String, symbol: String, color: Color)] = [
            ("Acorn", "leaf.fill", .green),
            ("Atlas", "globe.americas.fill", .blue),
            ("Beacon", "bolt.fill", .orange),
            ("Canvas", "paintpalette.fill", .pink),
            ("Cloudline", "cloud.fill", .cyan),
            ("Foundry", "hammer.fill", .indigo),
            ("Keystone", "building.columns.fill", .teal),
            ("Lighthouse", "light.beacon.max.fill", .red),
            ("Orbit", "moon.stars.fill", .purple),
            ("Parcel", "shippingbox.fill", .brown),
            ("Relay", "paperplane.fill", .blue),
            ("Summit", "mountain.2.fill", .green),
        ]

        func fetchAccounts(baseURL: URL, apiKey: String, includeSecrets: Bool) async throws -> [APIAccount] {
            try Self.services.enumerated().map { index, service in
                try account(id: index + 1, service: service.name)
            }
        }

        func previewAccount(baseURL: URL, apiKey: String, uri: String, customOTP: String?) async throws -> APIAccount {
            try account(id: 13, service: "Northstar")
        }

        func createAccount(baseURL: URL, apiKey: String, requestBody: AccountCreationRequest) async throws -> APIAccount
        {
            throw APIError.forbidden
        }

        private func account(id: Int, service: String) throws -> APIAccount {
            let suffix = Array("PABCDEFGHIJKL")[id - 1]
            let fields: [String: Any] = [
                "id": id, "service": service,
                "account": id.isMultiple(of: 3) ? "alex@studio.example" : "alex@example.com",
                "otp_type": "totp", "secret": "JBSWY3DPEHPK3PX\(suffix)", "digits": 6, "period": 30,
            ]
            return try JSONDecoder().decode(APIAccount.self, from: JSONSerialization.data(withJSONObject: fields))
        }
    }

    private final class ScreenshotSettings: AppConfigStore {
        var baseURLString: String?
        var requiresRelogin = false
        var hasPendingWatchClear = false
        var autoLockTimeoutSeconds = 0
        var lastSuccessfulSyncAt: Date?
        var transportPolicy = TransportPolicy.secureOnly
        var sessionRevision = 0
        var showsAccountIcons = true
        var groupsOTPCodes = false
    }

    private final class ScreenshotSecrets: SecretStore {
        private var token: String?
        private var key: Data?
        func saveAPIKey(_ value: String) { token = value }
        func loadAPIKey() -> String? { token }
        func deleteAPIKey() -> Bool {
            token = nil
            return true
        }
        func saveEncryptionKey(_ value: Data) { key = value }
        func loadEncryptionKey() -> Data? { key }
        func deleteEncryptionKey() -> Bool {
            key = nil
            return true
        }
    }
#endif
