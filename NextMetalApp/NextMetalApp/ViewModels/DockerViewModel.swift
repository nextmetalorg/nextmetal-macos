//
//  DockerViewModel.swift
//  NextMetalApp
//

import SwiftUI
import Combine

// ────────────────────────────── DEBUG LOG ──────────────────────────────
#if DEBUG
@inline(__always) private func dbg(_ items: Any...) {
    print("[DockerVM]", items.map { "\($0)" }.joined(separator: " "))
}
#else
@inline(__always) private func dbg(_: Any...) {}
#endif

// ─────────────────────────── PER‑TILE RUN STATE ────────────────────────
enum ImageState: Equatable {
    case remote
    case downloading(Double)          // progress 0 … 1
    case downloaded                   // image present, container stopped
    case running                      // container running

    var tint: Color {
        switch self {
        case .running:     .yellow
        case .downloaded:  .blue
        case .downloading: .blue
        case .remote:      .white
        }
    }
    var isDownloading: Bool {
        if case .downloading = self { return true }
        return false
    }
}

// ────────────────────────────── VIEW‑MODEL ─────────────────────────────
@MainActor
final class DockerViewModel: ObservableObject {
    
    @Published var containers: [DockerContainer] = []
    @Published var version   = "–"
    @Published var hubImages = [DockerImage]()
    @Published var state     = [String: ImageState]()   // keyed by `name`
    @Published var errorMessage: String?
    private var watchTask: Task<Void, Never>?

    /// Images ordered so hex buttons appear with running containers
    /// first, then ready images, offline ones and finally entries
    /// marked as "coming soon".
    var sortedImages: [DockerImage] {
        hubImages.sorted { lhs, rhs in
            @MainActor func priority(for img: DockerImage) -> Int {
                if img.status == 2 { return 3 }                // coming soon
                switch state[img.name] ?? .remote {
                case .running, .downloading: return 0          // running / downloading
                case .downloaded:           return 1           // ready
                case .remote:               return 2           // offline
                }
            }
            let p1 = priority(for: lhs)
            let p2 = priority(for: rhs)
            if p1 != p2 { return p1 < p2 }
            return lhs.name < rhs.name
        }
    }

    // MARK: – public helpers (unchanged)
    func startWatching() {
        guard watchTask == nil else { return }
        watchTask = Task {
            for await list in DockerEngine.watchNextMetal() {
                updateState(from: list)
            }
        }
    }

    func stopWatching() {
        watchTask?.cancel()
        watchTask = nil
    }

    private func updateState(from containers: [DockerContainer]) {
        var new = state
        for img in hubImages {
            if let ctr = containers.first(where: { repoMatches($0.image, img.hubURL) }) {
                new[img.name] = (ctr.state == "running") ? .running : .downloaded
            }
        }

        state.merge(new) { _, new in new }
    }


    // MARK: ‑‑ internals
    private let interval: TimeInterval = 43200
    private var cancellables = Set<AnyCancellable>()

    // MARK: ‑‑ init / bootstrap
    init() {
        Task { await bootstrap() }
    }

    private func bootstrap() async {
        await refreshCatalogue()
        await reconcile()

        Timer.publish(every: interval, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                Task { await self?.reconcile() }
            }
            .store(in: &cancellables)
    }

    // MARK: ‑‑ catalogue
    func refreshCatalogue() async {
        hubImages = await DockerModel.catalogue()
        if hubImages.isEmpty {
            errorMessage = "No public Docker images available."
        } else {
            errorMessage = nil
        }

        // seed state map for new entries
        for img in hubImages where state[img.name] == nil {
            state[img.name] = .remote
        }
    }

    // MARK: ‑‑ reconcile CLI ↔ catalogue
    func reconcile() async {
        await refreshCatalogue()
        guard !hubImages.isEmpty else { return }

        do {
            version = try await DockerEngine.version()

            for img in hubImages {
                guard img.status != 2 else { continue }
                let name = img.name
                let repo = img.hubURL
                let current = state[name] ?? .remote

                if let stateStr = try await DockerEngine.containerState(for: repo) {
                    state[name] = (stateStr == "running") ? .running : .downloaded

                } else if try await DockerEngine.imageExists(repo) {
                    if case let .downloading(p) = current {
                        state[name] = .downloading(p)
                    } else {
                        state[name] = .downloaded
                    }

                } else {
                    state[name] = .remote
                }
            }

        } catch {
            errorMessage = error.localizedDescription
            dbg("reconcile error –", error.localizedDescription)
        }
    }

    // MARK: ‑‑ tap handler (small FSM)
    func tapped(name: String) {
        guard let img = hubImages.first(where: { $0.name == name }) else { return }
        Task { await handle(img) }
    }

    private func handle(_ img: DockerImage) async {
        guard img.status != 2 else { return }
        let name = img.name
        let repo = img.hubURL            // shorthand

        switch state[name] ?? .remote {

        case .remote:
            state[name] = .downloading(0)
            try? await DockerEngine.pull(image: repo) { prog in
                Task { self.state[name] = .downloading(prog) }
            }
            state[name] = .downloaded

        case .downloaded:
            try? await DockerEngine.run(image: repo)
            state[name] = .running
            await CoreAPI.submitMiningReport(event: "start", image: repo)

        case .running:
            try? await DockerEngine.stopContainer(image: repo)
            state[name] = .downloaded
            await CoreAPI.submitMiningReport(event: "stop", image: repo)

        case .downloading:
            break                               // ignore additional taps
        }
        await reconcile()
    }

    // MARK: ‑‑ helpers for the view
    func statusLabel(for name: String) -> String {
        if let img = hubImages.first(where: { $0.name == name }), img.status == 2 {
            return "COMING SOON"
        }
        switch state[name] ?? .remote {
        case .remote:
            return "OFFLINE"
        case .downloading:
            return "DOWNLOADING"
        case .downloaded:
            return "READY"
        case .running:
            return "RUNNING"
        }
    }

    func progress(for name: String) -> Double {
        if case let .downloading(p) = state[name] { return p }
        return 0
    }

    func command(for img: DockerImage) -> String {
        guard img.status != 2 else { return "" }
        let repo = img.hubURL
        switch state[img.name] ?? .remote {
        case .remote:
            return "docker pull \(repo)"
        case .downloaded:
            return "docker run \(repo)"
        case .running:
            return "docker stop \(repo)"
        case .downloading:
            return ""
        }
    }

    // MARK: - repo helpers
    private func repoBase(_ repo: String) -> String {
        repo.components(separatedBy: ":").first ?? repo
    }

    private func repoMatches(_ lhs: String, _ rhs: String) -> Bool {
        repoBase(lhs).lowercased() == repoBase(rhs).lowercased()
    }
}

