import Foundation
import Darwin

/// Public-API per-core CPU monitor backed by Mach `host_processor_info` and `sysctlbyname`.
final class CPUMonitor {
    struct CoreTicks: Equatable {
        let user: UInt32
        let system: UInt32
        let idle: UInt32
        let nice: UInt32
    }

    private let hostPort: mach_port_t
    private var previousTicks: [CoreTicks]?
    private let performanceCoreCount: Int
    private let efficiencyCoreCount: Int

    init() {
        self.hostPort = mach_host_self()

        let perfLevels = Int(SysctlHelper.int32(for: "hw.nperflevels") ?? 0)
        if perfLevels >= 2 {
            let level0 = Int(SysctlHelper.int32(for: "hw.perflevel0.physicalcpu") ?? 0)
            let level1 = Int(SysctlHelper.int32(for: "hw.perflevel1.physicalcpu") ?? 0)
            let level0Name = (SysctlHelper.string(for: "hw.perflevel0.name") ?? "").lowercased()
            if level0Name.contains("efficiency") {
                self.efficiencyCoreCount = level0
                self.performanceCoreCount = level1
            } else {
                self.performanceCoreCount = level0
                self.efficiencyCoreCount = level1
            }
        } else {
            self.performanceCoreCount = 0
            self.efficiencyCoreCount = 0
        }
    }

    deinit {
        mach_port_deallocate(mach_task_self_, hostPort)
    }

    func sample() -> CPUMetrics {
        guard let currentTicks = readCoreTicks() else {
            return .empty
        }

        defer {
            previousTicks = currentTicks
        }

        guard let prev = previousTicks, prev.count == currentTicks.count else {
            // Prime baseline on first sample; return instant 0% per core with valid core count & topology.
            let initialCores = currentTicks.indices.map { index in
                CPUCoreUsage(
                    id: index,
                    kind: coreKind(for: index, totalCores: currentTicks.count),
                    userUsage: 0,
                    systemUsage: 0
                )
            }
            return CPUMetrics(
                totalUsage: 0,
                userUsage: 0,
                systemUsage: 0,
                idleUsage: 1,
                cores: initialCores,
                performanceCoreCount: performanceCoreCount,
                efficiencyCoreCount: efficiencyCoreCount
            )
        }

        return Self.computeMetrics(
            previous: prev,
            current: currentTicks,
            performanceCoreCount: performanceCoreCount,
            efficiencyCoreCount: efficiencyCoreCount,
            kindResolver: { index, total in
                self.coreKind(for: index, totalCores: total)
            }
        )
    }

    static func computeMetrics(
        previous: [CoreTicks],
        current: [CoreTicks],
        performanceCoreCount: Int,
        efficiencyCoreCount: Int,
        kindResolver: (Int, Int) -> CoreKind
    ) -> CPUMetrics {
        guard previous.count == current.count, !current.isEmpty else {
            return .empty
        }

        var sumUser: UInt64 = 0
        var sumSystem: UInt64 = 0
        var sumIdle: UInt64 = 0
        var sumTotal: UInt64 = 0
        var cores: [CPUCoreUsage] = []
        cores.reserveCapacity(current.count)

        for i in current.indices {
            let cur = current[i]
            let prev = previous[i]

            let dUser = UInt64(cur.user &- prev.user)
            let dNice = UInt64(cur.nice &- prev.nice)
            let dSystem = UInt64(cur.system &- prev.system)
            let dIdle = UInt64(cur.idle &- prev.idle)

            let userCombined = dUser + dNice
            let total = userCombined + dSystem + dIdle

            let userRatio = total > 0 ? Double(userCombined) / Double(total) : 0
            let systemRatio = total > 0 ? Double(dSystem) / Double(total) : 0

            cores.append(
                CPUCoreUsage(
                    id: i,
                    kind: kindResolver(i, current.count),
                    userUsage: min(max(userRatio, 0), 1),
                    systemUsage: min(max(systemRatio, 0), 1)
                )
            )

            sumUser += userCombined
            sumSystem += dSystem
            sumIdle += dIdle
            sumTotal += total
        }

        let totalUser = sumTotal > 0 ? Double(sumUser) / Double(sumTotal) : 0
        let totalSystem = sumTotal > 0 ? Double(sumSystem) / Double(sumTotal) : 0
        let totalIdle = sumTotal > 0 ? Double(sumIdle) / Double(sumTotal) : 1
        let totalActive = min(max(totalUser + totalSystem, 0), 1)

        return CPUMetrics(
            totalUsage: totalActive,
            userUsage: min(max(totalUser, 0), 1),
            systemUsage: min(max(totalSystem, 0), 1),
            idleUsage: min(max(totalIdle, 0), 1),
            cores: cores,
            performanceCoreCount: performanceCoreCount,
            efficiencyCoreCount: efficiencyCoreCount
        )
    }

    private func coreKind(for index: Int, totalCores: Int) -> CoreKind {
        guard performanceCoreCount > 0,
              efficiencyCoreCount > 0,
              performanceCoreCount + efficiencyCoreCount == totalCores else {
            return .standard
        }
        // On Apple A-series iOS kernels, E-cores are enumerated first followed by P-cores.
        return index < efficiencyCoreCount ? .efficiency : .performance
    }

    private func readCoreTicks() -> [CoreTicks]? {
        var numCPUsU: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0

        let result = host_processor_info(
            hostPort,
            PROCESSOR_CPU_LOAD_INFO,
            &numCPUsU,
            &cpuInfo,
            &numCPUInfo
        )

        guard result == KERN_SUCCESS, let info = cpuInfo else {
            return nil
        }

        defer {
            let size = vm_size_t(MemoryLayout<integer_t>.stride * Int(numCPUInfo))
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), size)
        }

        let coreCount = Int(numCPUsU)
        let stride = Int(CPU_STATE_MAX)
        guard coreCount > 0, Int(numCPUInfo) >= coreCount * stride else {
            return nil
        }

        var ticks: [CoreTicks] = []
        ticks.reserveCapacity(coreCount)

        for i in 0..<coreCount {
            let base = stride * i
            let user = UInt32(bitPattern: info[base + Int(CPU_STATE_USER)])
            let system = UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)])
            let idle = UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)])
            let nice = UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)])
            ticks.append(CoreTicks(user: user, system: system, idle: idle, nice: nice))
        }

        return ticks
    }
}
