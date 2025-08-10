//
//  DockerModel.swift
//  NextMetalApp
//

import Foundation

// ──────────────────────────────────────────────
// Debug helper (prints only on DEBUG builds)
// ──────────────────────────────────────────────
#if DEBUG
@inline(__always) private func dbg(_ items: Any...) {
    print("[DockerModel]", items.map { "\($0)" }.joined(separator: " "))
}
#else
@inline(__always) private func dbg(_: Any...) {}
#endif

// ──────────────────────────────────────────────
// DockerModel – network façade
// ──────────────────────────────────────────────

enum DockerModel {
    private static let fallback: [DockerImage] = [
        "storage", "agents", "database", "functions", "dApps", "hosting"
    ].map {
        DockerImage(id:        UUID(),
                    userId:    nil,
                    name:      $0.capitalized,
                    description:"",
                    hubURL:    "nextmetal/\($0)",
                    version:   "Null",
                    tags:      [],
                    status:    1,
                    createdAt: nil)
    }

    static func catalogue() async -> [DockerImage] {
        do {
            let all = try await CoreAPI.images()
            let pub = all.filter { $0.status == 1 || $0.status == 2 }
            return pub.isEmpty ? fallback : pub
        } catch {
            dbg("catalogue error:", error.localizedDescription)
            return fallback
        }
    }

}

