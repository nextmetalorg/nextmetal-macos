import Foundation
import SwiftUI

@MainActor
final class UpdateViewModel: ObservableObject {
    @Published var latestVersion: String = ""
    @Published var downloadURL: URL?
    @Published var isUpdateAvailable = false
    @Published var isDownloading = false

    private let service = UpdateService()

    var currentVersion: String { service.currentVersion() }

    func checkForUpdates() async {
        do {
            let info = try await service.fetchLatest()
            latestVersion = info.currentVersion
            downloadURL = info.downloadURL
            isUpdateAvailable = info.currentVersion.compare(currentVersion, options: .numeric) == .orderedDescending
        } catch {
            // silently ignore errors for now
        }
    }

    func downloadAndInstall() async {
        guard let url = downloadURL else { return }
        isDownloading = true
        do {
            let file = try await service.downloadDMG(from: url)
            isDownloading = false
            service.promptInstall(at: file)
        } catch {
            // handle download errors if needed
            isDownloading = false
        }
    }
}
