import SwiftData
import SwiftUI

@main
struct PorotosApp: App {
    private let container = Store.openOrRecover()

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
