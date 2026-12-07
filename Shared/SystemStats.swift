import Foundation
import Darwin
import IOKit

// MARK: - Models

struct DiskInfo: Identifiable, Hashable, Codable {
    var id: String { mountPoint }
    let name: String
    let mountPoint: String
    let totalBytes: UInt64
    let freeBytes: UInt64
    let isInternal: Bool

    var usedBytes: UInt64 { totalBytes > freeBytes ? totalBytes - freeBytes : 0 }
    var usedFraction: Double { totalBytes == 0 ? 0 : Double(usedBytes) / Double(totalBytes) }
}

struct StatsSnapshot: Codable, Hashable {
    let date: Date
    /// 0...1, all cores combined
    let cpuUsage: Double
    /// 0...1, nil if the GPU could not be read
    let gpuUsage: Double?
    let memoryUsedBytes: UInt64
    let memoryTotalBytes: UInt64
    /// "Normal", "Warning", "Critical", or nil if unavailable
    let memoryPressure: String?
    let disks: [DiskInfo]

    var memoryFraction: Double {
        memoryTotalBytes == 0 ? 0 : Double(memoryUsedBytes) / Double(memoryTotalBytes)
    }

    static let placeholder = StatsSnapshot(
        date: Date(), cpuUsage: 0.23, gpuUsage: 0.08,
        memoryUsedBytes: 11 << 30, memoryTotalBytes: 16 << 30, memoryPressure: "Normal",
        disks: [
            DiskInfo(name: "Macintosh HD", mountPoint: "/", totalBytes: 494 * 1_000_000_000,
                     freeBytes: 210 * 1_000_000_000, isInternal: true),
            DiskInfo(name: "USB Drive", mountPoint: "/Volumes/USB Drive", totalBytes: 64 * 1_000_000_000,
                     freeBytes: 40 * 1_000_000_000, isInternal: false)
        ])
}

// MARK: - Collector

enum SystemStats {

    /// Takes two CPU samples `interval` seconds apart and returns a full snapshot.
    static func snapshot(cpuSampleInterval interval: TimeInterval = 0.5) async -> StatsSnapshot {
        let first = cpuTicks()
        try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
        let second = cpuTicks()
        let mem = memory()
        return StatsSnapshot(
            date: Date(),
            cpuUsage: cpuUsage(from: first, to: second),
            gpuUsage: gpuUsage(),
            memoryUsedBytes: mem.used,
            memoryTotalBytes: mem.total,
            memoryPressure: memoryPressure(),
            disks: disks())
    }

    // MARK: CPU

    struct CPUTicks { let user, system, idle, nice: UInt64 }

    static func cpuTicks() -> CPUTicks? {
        var info = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        return CPUTicks(user: UInt64(info.cpu_ticks.0),
                        system: UInt64(info.cpu_ticks.1),
                        idle: UInt64(info.cpu_ticks.2),
                        nice: UInt64(info.cpu_ticks.3))
    }

    static func cpuUsage(from a: CPUTicks?, to b: CPUTicks?) -> Double {
        guard let a, let b else { return 0 }
        let busy = Double((b.user &- a.user) &+ (b.system &- a.system) &+ (b.nice &- a.nice))
        let idle = Double(b.idle &- a.idle)
        let total = busy + idle
        return total > 0 ? min(max(busy / total, 0), 1) : 0
    }

    // MARK: Memory (matches Activity Monitor's "Memory Used")

    static func memory() -> (used: UInt64, total: UInt64) {
        let total = ProcessInfo.processInfo.physicalMemory
        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (0, total) }
        let page = UInt64(vm_kernel_page_size)
        let appMemory = UInt64(stats.internal_page_count) &- UInt64(stats.purgeable_count)
        let used = (appMemory + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)) * page
        return (min(used, total), total)
    }

    static func memoryPressure() -> String? {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else { return nil }
        switch level {
        case 1: return "Normal"
        case 2: return "Warning"
        case 4: return "Critical"
        default: return nil
        }
    }

    // MARK: GPU (Apple Silicon and Intel both publish this on IOAccelerator)

    static func gpuUsage() -> Double? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var best: Double?
        var service = IOIteratorNext(iterator)
        while service != 0 {
            defer { IOObjectRelease(service); service = IOIteratorNext(iterator) }
            guard let prop = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString,
                                                             kCFAllocatorDefault, 0)?.takeRetainedValue(),
                  let dict = prop as? [String: Any] else { continue }
            let value = (dict["Device Utilization %"] ?? dict["GPU Activity(%)"]) as? NSNumber
            if let v = value?.doubleValue {
                best = max(best ?? 0, v / 100)
            }
        }
        return best.map { min(max($0, 0), 1) }
    }

    // MARK: Disks (internal drive + anything mounted under /Volumes, e.g. USB)

    static func disks() -> [DiskInfo] {
        var mounts: UnsafeMutablePointer<statfs>?
        let count = getmntinfo(&mounts, MNT_NOWAIT)
        guard count > 0, let mounts else { return [] }

        var result: [DiskInfo] = []
        var wholeDisk: [String: String] = [:]
        for i in 0..<Int(count) {
            var fs = mounts[i]
            let flags = UInt32(fs.f_flags)
            guard flags & UInt32(MNT_LOCAL) != 0 else { continue }   // skip network shares

            let mountPoint = withUnsafePointer(to: &fs.f_mntonname) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) { String(cString: $0) }
            }
            let device = withUnsafePointer(to: &fs.f_mntfromname) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) { String(cString: $0) }
            }
            let isRoot = mountPoint == "/"
            let isVolume = mountPoint.hasPrefix("/Volumes/")
            guard isRoot || isVolume else { continue }

            let name: String
            if isRoot {
                name = (try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeNameKey]).volumeName) ?? "Macintosh HD"
            } else {
                name = (mountPoint as NSString).lastPathComponent
                // Skip hidden mounts, e.g. Time Machine snapshots under /Volumes/.timemachine/…
                if mountPoint.split(separator: "/").contains(where: { $0.hasPrefix(".") }) { continue }
            }

            let blockSize = UInt64(fs.f_bsize)
            let total = UInt64(fs.f_blocks) * blockSize
            guard total > 0 else { continue }
            let free = UInt64(fs.f_bavail) * blockSize

            result.append(DiskInfo(name: name, mountPoint: mountPoint,
                                   totalBytes: total, freeBytes: free, isInternal: isRoot))
            wholeDisk[mountPoint] = wholeDiskID(device)
        }
        // Hide extra volumes that live on the same disk as Macintosh HD (e.g. "Recovery"):
        // they share its space and would just repeat its numbers.
        if let rootDisk = wholeDisk["/"] {
            result.removeAll { $0.mountPoint != "/" && wholeDisk[$0.mountPoint] == rootDisk }
        }
        // Several external volumes on the same disk with exactly the same size and free space
        // are the same storage seen twice (e.g. a backup drive and its Time Machine snapshot):
        // show it once, preferring a name that doesn't end in ".backup".
        var seen: [String: Int] = [:]
        var deduped: [DiskInfo] = []
        for disk in result {
            guard !disk.isInternal, let d = wholeDisk[disk.mountPoint] else { deduped.append(disk); continue }
            let key = "\(d)|\(disk.totalBytes)|\(disk.freeBytes)"
            if let i = seen[key] {
                if deduped[i].name.hasSuffix(".backup") && !disk.name.hasSuffix(".backup") { deduped[i] = disk }
            } else {
                seen[key] = deduped.count
                deduped.append(disk)
            }
        }
        return deduped.sorted { ($0.isInternal ? 0 : 1, $0.name) < ($1.isInternal ? 0 : 1, $1.name) }
    }
}

/// "/dev/disk3s1s1" -> "disk3"
private func wholeDiskID(_ device: String) -> String? {
    guard let r = device.range(of: #"disk\d+"#, options: .regularExpression) else { return nil }
    return String(device[r])
}

// MARK: - Formatting

enum Fmt {
    static func percent(_ v: Double?) -> String {
        guard let v else { return "n/a" }
        return "\(Int((v * 100).rounded()))%"
    }

    static func bytes(_ b: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(b), countStyle: .file)
    }

    /// "13.3" for 13.3 GB, "16" for 16.0 GB: for the compact "13.3 / 16 GB" line under the dial.
    static func memoryShort(_ b: UInt64) -> String {
        let gb = Double(b) / 1_073_741_824
        return gb.rounded() == gb || gb >= 100 ? String(format: "%.0f", gb) : String(format: "%.1f", gb)
    }

    static func memory(_ b: UInt64) -> String {
        String(format: "%.1f GB", Double(b) / 1_073_741_824)
    }
}
