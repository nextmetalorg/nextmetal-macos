//
//  DockerEngine.swift
//  NextMetal
//

import Foundation
import os.log

// MARK: – Runtime errors ------------------------------------------------------

#if DEBUG
@inline(__always) private func dbg(_ items: Any...) {
    print("[DockerEngine]", items.map { "\($0)" }.joined(separator: " "))
}
#else
@inline(__always) private func dbg(_: Any...) {}
#endif

enum DockerError: LocalizedError {
    case notInstalled, daemonDown, forbidden
    case commandFailed(String)

    var errorDescription: String? {
        switch self {
        case .notInstalled:            "Docker CLI not found"
        case .daemonDown:              "Docker daemon is not running"
        case .forbidden:               "Permission denied when accessing docker.sock"
        case .commandFailed(let out):  out
        }
    }
}

// MARK: – Plain value types ---------------------------------------------------


struct DockerContainer: Identifiable, Hashable {
    let id: String, names: String, image: String, status: String, state: String
}

// MARK: – Engine (static helper API) -----------------------------------------

enum DockerEngine {

    // MARK: Public helpers ­––––––––––––––––––––––––––––––––––––––––––––––––––
    @discardableResult
    static func version() async throws -> String {
        try await shell("docker --version")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }


    static func images() async throws -> [DockerImage] {
        let fmt = "--format '{{.Repository}}\t{{.Tag}}'"
        let raw = try await shell("docker images \(fmt)")

        return raw
            .split(separator: "\n")
            .compactMap { line in
                let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
                guard parts.count == 2 else { return nil }

                return DockerImage(
                    id:         UUID(),
                    userId:     nil,
                    name:       String(parts[0].split(separator: "/").last ?? ""),
                    description:"",
                    hubURL:     String(parts[0]),
                    version:    String(parts[1]),
                    tags:       [],
                    status:     1,
                    createdAt:  nil
                )
            }
    }


    static func containers() async throws -> [DockerContainer] {
        let fmt = "--format '{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}\t{{.State}}'"
        let raw = try await shell("docker ps -a \(fmt)")
        return raw
            .split(separator: "\n")
            .compactMap { line in
                let p = line.split(separator: "\t", omittingEmptySubsequences: false)
                guard p.count == 5 else { return nil }
                return DockerContainer(id:     String(p[0]),
                                       names:  String(p[1]),
                                       image:  String(p[2]),
                                       status: String(p[3]),
                                       state:  String(p[4]))
            }
    }

    // Pull image – report 0 … 1 progress in a closure if supplied.
    static func pull(image: String,
                     progress: ((Double) -> Void)? = nil) async throws {
        progress?(0)
        _ = try await shell("docker pull \(image)")
        progress?(1)
    }

    // Run container in detached mode; re‑uses container if it already exists.
    static func run(image: String) async throws {
        let safe = makeSafeName(from: image)
        let exists = try? await shell("docker container inspect \(safe)_app --format '{{.Name}}'")
        if exists?.isEmpty ?? true {
            _ = try await shell("docker run -d --name \(safe)_app \(image)")
        } else {
            _ = try await shell("docker start \(safe)_app")
        }
    }

    static func stopContainer(image: String) async throws {
        let safe = makeSafeName(from: image)
        _ = try? await shell("docker stop \(safe)_app")
    }
    
    static func stopAllNextMetal() async {
        guard let list = try? await containers() else { return }
        for ctr in list where ctr.image.hasPrefix("nextmetal/") {
            _ = try? await shell("docker stop \(ctr.id)")
        }
    }

    static func watchNextMetal(interval: TimeInterval = 3) -> AsyncStream<[DockerContainer]> {
        AsyncStream { continuation in
            Task.detached { @MainActor in
                var last: [DockerContainer] = []
                while !Task.isCancelled {
                    do {
                        let all  = try await containers()
                        let next = all.filter { $0.image.hasPrefix("nextmetal/") }
                        if next != last {
                            continuation.yield(next)
                            last = next
                        }
                    } catch {
                        // silently ignore; could log if you like
                    }
                    try? await Task.sleep(for: .seconds(interval))
                }
                continuation.finish()
            }
        }
    }

    // MARK: - Helpers ----------------------------------------------------------

    /// Returns `true` when the image exists locally, ignoring tags.
    static func imageExists(_ repo: String) async throws -> Bool {
        let base = stripTag(from: repo)
        return try await images().contains { stripTag(from: $0.hubURL) == base }
    }

    /// Returns the container state (`running`, `exited`, etc.) for a repository.
    /// The search ignores tag differences. Returns `nil` when no container exists.
    static func containerState(for repo: String) async throws -> String? {
        let base = stripTag(from: repo)
        let all = try await containers()
        return all.first(where: { stripTag(from: $0.image) == base })?.state
    }

    // MARK: Private glue ­–––––––––––––––––––––––––––––––––––––––––––––––––––

    private static func makeSafeName(from repo: String) -> String {
        repo.replacingOccurrences(of: "[:/]", with: "_", options: .regularExpression)
        
    }

    private static func stripTag(from repo: String) -> String {
        repo.components(separatedBy: ":").first ?? repo
    }

    /// Async shell helper; funnels every exit‑path through `DockerError`.
    @discardableResult
    private static func shell(_ raw: String) async throws -> String {
        let dockerBin = try resolveDockerBinary()
        var comps = raw.split(separator: " ").map(String.init)
        if comps.first == "docker" { comps[0] = dockerBin }
        let cmd = comps.joined(separator: " ")

        let task          = Process()
        task.launchPath   = "/bin/zsh"
        task.arguments    = ["-c", cmd]
        let pipe          = Pipe()
        task.standardOutput = pipe
        task.standardError  = pipe

        try task.run()

        return try await withCheckedThrowingContinuation { cont in
            task.terminationHandler = { _ in
                let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(),
                                 as: UTF8.self)

                if task.terminationStatus == 0 { cont.resume(returning: out); return }

                if out.contains("permission denied") && out.contains("docker.sock") {
                    cont.resume(throwing: DockerError.forbidden); return
                }
                if out.contains("Is the docker daemon running") {
                    cont.resume(throwing: DockerError.daemonDown); return
                }
                cont.resume(throwing: DockerError.commandFailed(out))
            }
        }
    }

    // MARK: – binary discovery
    private static func resolveDockerBinary() throws -> String {
        if let env = ProcessInfo.processInfo.environment["DOCKER_CLI_PATH"],
           FileManager.default.isExecutableFile(atPath: env) { return env }

        let candidates = [
            "/opt/homebrew/bin/docker",
            "/usr/local/bin/docker",
            "/Applications/Docker.app/Contents/Resources/bin/docker"
        ]
        if let p = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
            return p
        }

        // fall back to `which docker`
        let which = Process()
        which.launchPath = "/usr/bin/which"
        which.arguments  = ["docker"]
        let pipe = Pipe()
        which.standardOutput = pipe
        try which.run()
        which.waitUntilExit()
        if which.terminationStatus == 0 {
            let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(),
                             as: UTF8.self)
            let path = out.trimmingCharacters(in: .whitespacesAndNewlines)
            if !path.isEmpty { return path }
        }
        throw DockerError.notInstalled
    }
    
    private static func dockerPath() -> String? {
        let env = ProcessInfo.processInfo.environment["DOCKER_CLI_PATH"]
        let cand = [env,
                    "/opt/homebrew/bin/docker",
                    "/usr/local/bin/docker",
                    "/Applications/Docker.app/Contents/Resources/bin/docker"].compactMap { $0 }
        return cand.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    private static func whichDocker() throws -> String? {
        let p = Process(); p.launchPath = "/usr/bin/which"; p.arguments = ["docker"]
        let pipe = Pipe(); p.standardOutput = pipe; try p.run(); p.waitUntilExit()
        guard p.terminationStatus == 0 else { return nil }
        return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
