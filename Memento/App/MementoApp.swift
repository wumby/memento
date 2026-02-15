import SwiftUI
import SwiftData

@main
struct MementoApp: App {
    private let persistence = PersistenceController.shared
    @StateObject private var assetStore = AssetStore.shared
    @StateObject private var exportSettings = ExportSettingsStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(assetStore)
                .environmentObject(exportSettings)
        }
        .modelContainer(persistence.container)
    }
}
