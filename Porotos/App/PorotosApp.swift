import SwiftData
import SwiftUI

@main
struct PorotosApp: App {
    private let container: ModelContainer = {
        #if DEBUG
        if DemoData.isRequested, let demo = try? DemoData.container() { return demo }
        #endif
        return Store.openOrRecover()
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .task { await LiveActivityCoordinator.shared.endStale() }
        }
        .modelContainer(container)
    }
}
