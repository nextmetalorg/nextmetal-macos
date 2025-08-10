import Foundation
import AppKit

/// JSON returned from `/api/client/version`
struct VersionResponse: Decodable {
    struct VersionInfo: Decodable {
        let os: String
        let currentVersion: String
        let downloadURL: URL

        enum CodingKeys: String, CodingKey {
            case os
            case currentVersion = "current_version"
            case downloadURL    = "download_url"
        }
    }
    let version: VersionInfo
}

enum UpdateServiceError: Error { case invalidResponse }

struct UpdateService {

    // MARK: – Configuration
    /// Endpoint returning the latest version for this client
    var feedURL = URL(string: "https://www.nextmetal.org/api/client/version?os=macos&channel=stable")!

    // MARK: – Public helpers
    func currentVersion() -> String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    /// Call this from `applicationDidFinishLaunching` or `.onAppear {}`.
    func checkForUpdate() {
        // local build
        let local = currentVersion()
        print("[Update] client version:", local)

        // remote build (async)
        Task.detached {
            do {
                let remote = try await fetchLatest()
                print("[Update] server version:", remote.currentVersion)

                if remote.currentVersion.compare(local, options: .numeric) == .orderedDescending {
                    print("[Update] A newer version is available.")
                    // present upgrade UI or auto-download if you like
                } else {
                    print("[Update] You are up to date.")
                }
            } catch {
                print("[Update] Failed to fetch version:", error.localizedDescription)
            }
        }
    }

    // MARK: – Internals
    func fetchLatest() async throws -> VersionResponse.VersionInfo {
        let (data, response) = try await URLSession.shared.data(from: feedURL)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw UpdateServiceError.invalidResponse
        }
        return try JSONDecoder().decode(VersionResponse.self, from: data).version
    }

    func downloadDMG(from url: URL) async throws -> URL {
        let (tmp, _) = try await URLSession.shared.download(from: url)
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
        let dest = downloads.appendingPathComponent(url.lastPathComponent)
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.moveItem(at: tmp, to: dest)
        return dest
    }

    /// Prompts the user to open the downloads folder and quits the app.
    @MainActor
    func promptInstall(at fileURL: URL) {
        let alert = NSAlert()
        alert.messageText = "Update Ready"
        alert.informativeText = "The installer has been downloaded. Install now?"
        alert.addButton(withTitle: "Update")
        alert.addButton(withTitle: "Cancel")
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            NSWorkspace.shared.activateFileViewerSelecting([fileURL])
            NSApp.terminate(nil)
        }
    }
}
