import SwiftUI

@main
struct SonicModManagerApp: App {
    @StateObject private var store = ModManagerStore()

    var body: some Scene {
        WindowGroup {
            SA1RootContainerView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
