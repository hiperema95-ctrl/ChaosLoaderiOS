import Foundation
import UIKit
import UniformTypeIdentifiers

/// Presents native UIKit `UIDocumentPickerViewController` directly on the topmost `UIViewController`
/// (never nested inside a SwiftUI `.sheet`, which breaks the top-right "Apri"/"Salva" button on iOS 18+).
@MainActor
final class NativeDocumentPickerPresenter: NSObject, UIDocumentPickerDelegate {
    static let shared = NativeDocumentPickerPresenter()

    private var onPickURLs: (([URL]) -> Void)?
    private var onExportComplete: ((Bool) -> Void)?

    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        let keyWindow = scenes
            .flatMap(\.windows)
            .first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        var root = keyWindow?.rootViewController
        while let presented = root?.presentedViewController {
            root = presented
        }
        return root
    }

    /// Presents the native folder picker directly on the root UIViewController (1-arg Apple initializer, no `.sheet` wrapper).
    func presentFolderPicker(onPick: @escaping ([URL]) -> Void) {
        guard let presenter = topViewController() else { return }
        onPickURLs = onPick
        onExportComplete = nil

        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
        picker.delegate = self
        picker.allowsMultipleSelection = false
        picker.shouldShowFileExtensions = true
        presenter.present(picker, animated: true)
    }

    /// Presents the native iOS Export / Save-to-Files sheet (`forExporting:asCopy:true`) directly on the root UIViewController
    /// so users can save the complete ready-to-play `mods/` folder straight into `Su iPhone -> EdgyiOS -> ShadowRecomp`.
    func presentExport(urls: [URL], onComplete: @escaping (Bool) -> Void) {
        guard let presenter = topViewController(), !urls.isEmpty else {
            onComplete(false)
            return
        }
        onPickURLs = nil
        onExportComplete = onComplete

        let picker = UIDocumentPickerViewController(forExporting: urls, asCopy: true)
        picker.delegate = self
        presenter.present(picker, animated: true)
    }

    nonisolated func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        Task { @MainActor in
            if let pickCb = self.onPickURLs {
                self.onPickURLs = nil
                pickCb(urls)
            } else if let exportCb = self.onExportComplete {
                self.onExportComplete = nil
                exportCb(!urls.isEmpty)
            }
        }
    }

    nonisolated func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        Task { @MainActor in
            self.onPickURLs = nil
            if let exportCb = self.onExportComplete {
                self.onExportComplete = nil
                exportCb(false)
            }
        }
    }
}
