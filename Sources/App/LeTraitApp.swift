import SwiftUI
import SwiftData

@main
struct LeTraitApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(Theme.plotter)
                .modelContainer(Self.container)
        }
    }

    /// SwiftData container for saved traces. Falls back to an in-memory store if
    /// the on-disk store can't be opened, so the app never fails to launch.
    static let container: ModelContainer = {
        let schema = Schema([TraitProject.self])
        do {
            return try ModelContainer(for: schema)
        } catch {
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            return try! ModelContainer(for: schema, configurations: config)
        }
    }()
}
