import SwiftUI

@main
struct SonicModManagerApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = ModManagerStore()

    var body: some Scene {
        WindowGroup {
            SA1RootContainerView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .onAppear {
                    SA1BackgroundMusic.shared.start()
                }
        }
        .onChange(of: scenePhase) { _, newPhase in
            SA1BackgroundMusic.shared.handleScenePhase(newPhase)
        }
    }
}
