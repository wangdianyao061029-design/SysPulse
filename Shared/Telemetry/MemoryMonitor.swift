import Foundation
import Darwin
import os
#if canImport(os.proc)
import os.proc
#endif

/// Public-API system RAM monitor using Mach `host_statistics64` and `os_proc_available_memory`.
final class MemoryMonitor {
    private let hostPort: mach_port_t
    private let pageSize: UInt64

    init() {
        self.hostPort = mach_host_self()
        var size: vm_size_t = 0
        if host_page_size(hostPort, &size) == KERN_SUCCESS && size > 0 {
            self.pageSize = UInt64(size)
        } else {
            self.pageSize = 16_384
        }
    }

    deinit {
        mach_port_deallocate(mach_task_self_, hostPort)
    }

    func sample() -> MemoryMetrics {
        let totalPhysical = ProcessInfo.processInfo.physicalMemory

        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
        )

        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(hostPort, HOST_VM_INFO64, rebound, &count)
            }
        }

        guard result == KERN_SUCCESS else {
            return MemoryMetrics(
                totalBytes: totalPhysical,
                usedBytes: 0,
                activeBytes: 0,
                wiredBytes: 0,
                compressedBytes: 0,
                inactiveBytes: 0,
                freeBytes: totalPhysical,
                appAvailableBytes: UInt64(max(0, os_proc_available_memory()))
            )
        }

        let active = UInt64(stats.active_count) &* pageSize
        let inactive = UInt64(stats.inactive_count) &* pageSize
        let wired = UInt64(stats.wire_count) &* pageSize
        let compressed = UInt64(stats.compressor_page_count) &* pageSize
        let free = UInt64(stats.free_count) &* pageSize
        let internalPages = UInt64(stats.internal_page_count) &* pageSize
        let purgeable = UInt64(stats.purgeable_count) &* pageSize

        // Aligns with Apple Activity Monitor calculation: App Memory (internal - purgeable) + Wired + Compressed
        let appMemory = internalPages > purgeable ? (internalPages - purgeable) : internalPages
        let computedUsed = appMemory &+ wired &+ compressed
        let used = min(totalPhysical, computedUsed)
        let appAvailable = UInt64(max(0, os_proc_available_memory()))

        return MemoryMetrics(
            totalBytes: totalPhysical,
            usedBytes: used,
            activeBytes: active,
            wiredBytes: wired,
            compressedBytes: compressed,
            inactiveBytes: inactive,
            freeBytes: free,
            appAvailableBytes: appAvailable
        )
    }
}
