import Foundation
import Metal

struct HostSnapshot: Codable, Equatable {
    struct GPU: Codable, Equatable, Identifiable {
        let name: String
        let registryID: UInt64
        let vramMB: UInt64
        let supportsApple7: Bool
        var id: UInt64 { registryID }
    }

    let cpuBrand: String
    let coreCount: UInt64
    let cpuFrequency: UInt64
    let memoryBytes: UInt64
    let osVersion: String
    let kernelVersion: String
    let gpus: [GPU]

    static let empty = HostSnapshot(cpuBrand: "", coreCount: 0, cpuFrequency: 0, memoryBytes: 0, osVersion: "", kernelVersion: "", gpus: [])

    static func read() async -> HostSnapshot {
        let cpuBrand = Sysctl.string("machdep.cpu.brand_string")
        let coreCount = Sysctl.uint64("hw.physicalcpu_max")
        let cpuFrequency = Sysctl.uint64("hw.cpufrequency")
        let memoryBytes = Sysctl.uint64("hw.memsize")

        let os = ProcessInfo.processInfo.operatingSystemVersion
        let osVersion = "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"

        var uts = utsname()
        uname(&uts)
        let kernel = withUnsafePointer(to: &uts.release) {
            $0.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) {
                String(cString: $0)
            }
        }

        var gpus: [GPU] = []
        for device in MTLCopyAllDevices() {
            let vram = UInt64(device.currentAllocatedSize / 1_048_576)
            let supports = device.supportsFamily(.apple7)
            gpus.append(GPU(name: device.name, registryID: device.registryID, vramMB: vram, supportsApple7: supports))
        }

        return HostSnapshot(cpuBrand: cpuBrand, coreCount: coreCount, cpuFrequency: cpuFrequency, memoryBytes: memoryBytes, osVersion: osVersion, kernelVersion: kernel, gpus: gpus)
    }
}
