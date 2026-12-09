import SwiftUI
import SwiftData

@main
struct AutoSaveCraftApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(SharedModelContainer.shared)
    }
}
