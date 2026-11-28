import SwiftUI
import UIKit

final class SonicModAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        AppDiagnosticLogger.shared.log("URLSESSION", "AppDelegate handleEventsForBackgroundURLSession id=\(identifier)")
        BackgroundModDownloader.shared.registerBackgroundCompletionHandler(completionHandler)
    }
}

@main
struct SonicModManagerApp: App {
    @UIApplicationDelegateAdaptor(SonicModAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = ModManagerStore()

    var body: some Scene {
        WindowGroup {
            SA1RootContainerView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .onAppear {
                    AppDiagnosticLogger.shared.logLaunchHeader()
                    SA1BackgroundMusic.shared.start()
                }
                .onOpenURL { url in
                    store.handleIncomingOneClickURL(url)
                }
        }
        .onChange(of: scenePhase) { _, newPhase in
            SA1BackgroundMusic.shared.handleScenePhase(newPhase)
            store.handleScenePhase(newPhase)
        }
    }
}
