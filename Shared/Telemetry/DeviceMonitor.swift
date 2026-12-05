import Foundation
import Darwin

/// Offline Apple device & chip specification catalog with dynamic hardware fallback.
final class DeviceSpecRepository: Sendable {
    static let shared = DeviceSpecRepository()

    private let specsByIdentifier: [String: DeviceSpec]

    init(bundle: Bundle = L10n.bundle) {
        var lookup: [String: DeviceSpec] = [:]
        let url = bundle.url(forResource: "DeviceSpecs", withExtension: "json")
            ?? Bundle.main.url(forResource: "DeviceSpecs", withExtension: "json")

        if let url,
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([DeviceSpec].self, from: data) {
            for spec in decoded {
                lookup[spec.identifier] = spec
            }
        }
        self.specsByIdentifier = lookup
    }

    func lookup(identifier: String) -> (spec: DeviceSpec, matched: Bool) {
        if let matched = specsByIdentifier[identifier] {
            return (matched, true)
        }
        return (dynamicFallbackSpec(for: identifier), false)
    }

    private func dynamicFallbackSpec(for identifier: String) -> DeviceSpec {
        let totalCores = ProcessInfo.processInfo.processorCount
        let perf0 = Int(SysctlHelper.int32(for: "hw.perflevel0.physicalcpu") ?? 0)
        let perf1 = Int(SysctlHelper.int32(for: "hw.perflevel1.physicalcpu") ?? 0)
        let cpuDesc: String
        if perf0 > 0 && perf1 > 0 {
            cpuDesc = "\(perf0 + perf1)-core (\(perf0)P + \(perf1)E)"
        } else {
            cpuDesc = "\(totalCores)-core"
        }

        let ramGB = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0
        let roundedRAM = Int(ramGB.rounded())
        let ramDesc = roundedRAM > 0 ? "\(roundedRAM) GB Unified Memory" : MetricFormatters.memory(ProcessInfo.processInfo.physicalMemory)

        let friendlyModel = identifier.isEmpty ? "iPhone" : identifier

        return DeviceSpec(
            identifier: identifier,
            marketingName: friendlyModel,
            chipName: "Apple Silicon",
            architecture: "ARM64 (64-bit)",
            processNode: "—",
            cpuSummary: cpuDesc,
            gpuSummary: "Apple Integrated GPU",
            neuralEngine: "Apple Neural Engine",
            ramSpec: ramDesc,
            releaseYear: nil
        )
    }
}

/// Public-API device model, OS version, kernel boot time, and uptime reader.
enum DeviceMonitor {
    static func readDeviceInfo(repository: DeviceSpecRepository = .shared) -> DeviceInfo {
        let identifier = rawModelIdentifier()
        let (spec, matched) = repository.lookup(identifier: identifier)
        let bootDate = readBootDate()
        let uptime = max(0, Date().timeIntervalSince(bootDate))

        let osVersionStruct = ProcessInfo.processInfo.operatingSystemVersion
        let osVersion: String
        if osVersionStruct.patchVersion > 0 {
            osVersion = "\(osVersionStruct.majorVersion).\(osVersionStruct.minorVersion).\(osVersionStruct.patchVersion)"
        } else {
            osVersion = "\(osVersionStruct.majorVersion).\(osVersionStruct.minorVersion)"
        }

        let osName = identifier.hasPrefix("iPad") ? "iPadOS" : "iOS"
        let osBuild = SysctlHelper.string(for: "kern.osversion") ?? ""

        return DeviceInfo(
            identifier: identifier,
            marketingName: spec.marketingName,
            osName: osName,
            osVersion: osVersion,
            osBuild: osBuild,
            bootDate: bootDate,
            uptime: uptime,
            spec: spec,
            isDatabaseMatched: matched
        )
    }

    static func rawModelIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) {
                String(cString: $0)
            }
        }

        if machine == "x86_64" || machine == "arm64",
           let simModel = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"],
           !simModel.isEmpty {
            return simModel
        }
        return machine
    }

    static func readBootDate() -> Date {
        var boottime = timeval()
        var size = MemoryLayout<timeval>.stride
        var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]

        if sysctl(&mib, 2, &boottime, &size, nil, 0) == 0 && boottime.tv_sec > 0 {
            let seconds = TimeInterval(boottime.tv_sec) + TimeInterval(boottime.tv_usec) / 1_000_000.0
            return Date(timeIntervalSince1970: seconds)
        }

        return Date().addingTimeInterval(-ProcessInfo.processInfo.systemUptime)
    }
}
