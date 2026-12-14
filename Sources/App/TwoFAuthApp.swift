import SwiftData
import SwiftUI

@main
struct TwoFAuthApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let appModel: AppModel?
    private let backgroundSyncManager: BackgroundSyncManager?
    private let modelContainer: ModelContainer?
    private let startupErrorMessage: String?

    init() {
        do {
            #if DEBUG
                if ScreenshotFixtures.enabled {
                    let (container, model) = try ScreenshotFixtures.makeSession()
                    self.modelContainer = container
                    self.appModel = model
                    self.backgroundSyncManager = nil
                    self.startupErrorMessage = nil
                    return
                }
            #endif
            let container = try Self.makeModelContainer()
            let configStore: any AppConfigStore = UserDefaultsAppConfigStore()
            let secretStore: any SecretStore = KeychainSecretStore()
            let cryptoStore: any CryptoStore = AESGCMCryptoStore(secretStore: secretStore)
            let apiClient: any APIClient = URLSessionAPIClient()
            let repository: any AccountRepository = DefaultAccountRepository(apiClient: apiClient, cryptoStore: cryptoStore)
            let watchManager = WatchSyncManager(configStore: configStore)
            let backgroundManager = BackgroundSyncManager(
                modelContainer: container,
                configStore: configStore,
                secretStore: secretStore,
                repository: repository,
                clearWatchSnapshot: {
                    watchManager.pushEmptySnapshot()
                }
            )
            watchManager.activate()
            watchManager.resumePendingSyncIfNeeded()

            backgroundManager.register()
            self.appModel = AppModel(
                modelContext: container.mainContext,
                configStore: configStore,
                secretStore: secretStore,
                repository: repository,
                scheduleBackgroundRefresh: {
                    backgroundManager.scheduleAppRefresh()
                },
                pushWatchSnapshot: {
                    watchManager.pushLatestSnapshot(from: container.mainContext, repository: repository)
                },
                clearWatchSnapshot: {
                    watchManager.pushEmptySnapshot()
                }
            )
            self.backgroundSyncManager = backgroundManager
            self.modelContainer = container
            self.startupErrorMessage = nil
        } catch {
            #if DEBUG
                fatalError("Failed to create ModelContainer: \(error)")
            #else
                self.appModel = nil
                self.backgroundSyncManager = nil
                self.modelContainer = nil
                self.startupErrorMessage = String(localized: "startup.error.model_container")
            #endif
        }
    }

    var body: some Scene {
        WindowGroup {
            if let appModel, let modelContainer {
                ContentView()
                    .environmentObject(appModel)
                    .modelContainer(modelContainer)
                    .task {
                        await appModel.bootstrap()
                        backgroundSyncManager?.scheduleAppRefresh()
                    }
                    .onChange(of: scenePhase) { _, newPhase in
                        appModel.handleScenePhaseChange(newPhase)
                        if newPhase == .background {
                            backgroundSyncManager?.scheduleAppRefresh()
                        }
                    }
            } else {
                StartupErrorView(
                    message: startupErrorMessage ?? String(localized: "startup.error.generic"),
                    onResetData: resetPersistentData
                )
            }
        }
    }

    private static func makeModelContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(url: try persistentStoreURL())
        return try ModelContainer(for: AccountEntity.self, configurations: configuration)
    }

    private static func persistentStoreURL() throws -> URL {
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return appSupport.appendingPathComponent("2FAuth.store")
    }

    private func resetPersistentData() throws {
        let fileManager = FileManager.default
        try Self.resetPersistentData(
            storeURL: Self.persistentStoreURL(),
            iconCacheDirectory: AccountIconCache.defaultCacheDirectory(fileManager: fileManager),
            fileManager: fileManager
        )
    }

    static func resetPersistentData(
        storeURL: URL,
        iconCacheDirectory: URL,
        fileManager: FileManager
    ) throws {
        let urls = [
            storeURL,
            URL(fileURLWithPath: storeURL.path + "-shm"),
            URL(fileURLWithPath: storeURL.path + "-wal"),
        ]

        for url in urls where fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
        try AccountIconCache.removePersistentData(
            fileManager: fileManager,
            cacheDirectory: iconCacheDirectory
        )
    }
}

private struct StartupErrorView: View {
    let message: String
    let onResetData: () throws -> Void
    @State private var recoveryMessage: String?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text(String(localized: "startup.error.title"))
                .font(.headline)
            Text(message)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button(String(localized: "startup.error.reset_data"), role: .destructive) {
                do {
                    try onResetData()
                    recoveryMessage = String(localized: "startup.error.reset_success")
                } catch {
                    recoveryMessage = String(localized: "startup.error.reset_failed")
                }
            }
            .padding(.top, 8)
            if let recoveryMessage {
                Text(recoveryMessage)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: 420)
        .padding(24)
    }
}
