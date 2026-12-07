import Foundation

// MARK: - Preferences

enum RefreshIntervalOption: Double, CaseIterable, Identifiable, Codable, Sendable {
    case halfSecond = 0.5
    case oneSecond = 1.0
    case twoSeconds = 2.0
    case fiveSeconds = 5.0

    var id: Double { rawValue }

    var label: String {
        if rawValue < 1.0 {
            return String(format: "%.1fs", rawValue)
        } else {
            return String(format: "%.0fs", rawValue)
        }
    }
}

enum SpeedUnitPreference: String, CaseIterable, Identifiable, Codable, Sendable {
    case bytesPerSecond
    case bitsPerSecond

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bytesPerSecond:
            return L10n.tr("settings.unit_bytes", fallback: "Bytes/s (KB/s, MB/s)")
        case .bitsPerSecond:
            return L10n.tr("settings.unit_bits", fallback: "Bits/s (Kbps, Mbps)")
        }
    }
}

enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case simplifiedChinese = "zh-Hans"
    case english = "en"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .simplifiedChinese:
            return "简体中文"
        case .english:
            return "English"
        }
    }

    var locale: Locale {
        Locale(identifier: rawValue)
    }

    static var systemDefault: AppLanguage {
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? "en"
        return preferred.hasPrefix("zh") ? .simplifiedChinese : .english
    }
}

// MARK: - Floating Window (Picture-in-Picture)

enum FloatingOverlayMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case global
    case device
    case cpu
    case memory
    case storage
    case thermal
    case network

    var id: String { rawValue }

    var title: String {
        switch self {
        case .global:
            return L10n.tr("floating.mode.global", fallback: "Global Overview")
        case .device:
            return L10n.tr("floating.mode.device", fallback: "Device & Uptime")
        case .cpu:
            return L10n.tr("floating.mode.cpu", fallback: "CPU Usage")
        case .memory:
            return L10n.tr("floating.mode.memory", fallback: "Memory")
        case .storage:
            return L10n.tr("floating.mode.storage", fallback: "Storage")
        case .thermal:
            return L10n.tr("floating.mode.thermal", fallback: "Thermal State")
        case .network:
            return L10n.tr("floating.mode.network", fallback: "Network Speed")
        }
    }

    var symbolName: String {
        switch self {
        case .global: return "pip"
        case .device: return "iphone"
        case .cpu: return "cpu"
        case .memory: return "memorychip"
        case .storage: return "internaldrive"
        case .thermal: return "thermometer.medium"
        case .network: return "network"
        }
    }
}

enum FloatingMetricItem: String, CaseIterable, Identifiable, Codable, Sendable {
    case cpu
    case memory
    case network
    case thermal
    case storage
    case uptime

    var id: String { rawValue }

    static let defaultSelection: [FloatingMetricItem] = [.cpu, .memory, .network, .thermal]

    var title: String {
        switch self {
        case .cpu:
            return L10n.tr("cpu.usage_title", fallback: "CPU Usage")
        case .memory:
            return L10n.tr("memory.title", fallback: "Memory")
        case .network:
            return L10n.tr("network.title", fallback: "Network Speed")
        case .thermal:
            return L10n.tr("thermal.title", fallback: "Thermal State")
        case .storage:
            return L10n.tr("storage.title", fallback: "Storage")
        case .uptime:
            return L10n.tr("device.uptime", fallback: "Uptime")
        }
    }

    var shortTitle: String {
        switch self {
        case .cpu:
            return L10n.tr("floating.metric.cpu_short", fallback: "CPU")
        case .memory:
            return L10n.tr("floating.metric.memory_short", fallback: "RAM")
        case .network:
            return L10n.tr("floating.metric.network_short", fallback: "NET")
        case .thermal:
            return L10n.tr("floating.metric.thermal_short", fallback: "Thermal")
        case .storage:
            return L10n.tr("floating.metric.storage_short", fallback: "Storage")
        case .uptime:
            return L10n.tr("floating.metric.uptime_short", fallback: "Uptime")
        }
    }

    var symbolName: String {
        switch self {
        case .cpu: return "cpu"
        case .memory: return "memorychip"
        case .network: return "arrow.up.arrow.down"
        case .thermal: return "thermometer.medium"
        case .storage: return "internaldrive"
        case .uptime: return "clock"
        }
    }
}

// MARK: - CPU

enum CoreKind: String, Codable, Sendable {
    case performance
    case efficiency
    case standard

    var shortLabel: String {
        switch self {
        case .performance:
            return L10n.tr("cpu.p_core", fallback: "P-Core")
        case .efficiency:
            return L10n.tr("cpu.e_core", fallback: "E-Core")
        case .standard:
            return L10n.tr("cpu.standard_core", fallback: "Core")
        }
    }
}

struct CPUCoreUsage: Identifiable, Equatable, Sendable {
    let id: Int
    let kind: CoreKind
    let userUsage: Double      // 0...1
    let systemUsage: Double    // 0...1

    var totalUsage: Double {
        min(max(userUsage + systemUsage, 0), 1)
    }
}

struct CPUMetrics: Equatable, Sendable {
    let totalUsage: Double         // 0...1
    let userUsage: Double          // 0...1
    let systemUsage: Double        // 0...1
    let idleUsage: Double          // 0...1
    let cores: [CPUCoreUsage]
    let performanceCoreCount: Int
    let efficiencyCoreCount: Int

    var coreCount: Int {
        cores.count
    }

    var topologyDescription: String {
        if performanceCoreCount > 0 && efficiencyCoreCount > 0 {
            return L10n.format(
                "cpu.topology_hybrid_format",
                fallback: "%dP + %dE (%d Cores)",
                performanceCoreCount,
                efficiencyCoreCount,
                performanceCoreCount + efficiencyCoreCount
            )
        } else {
            return L10n.format(
                "cpu.topology_uniform_format",
                fallback: "%d Physical Cores",
                max(coreCount, ProcessInfo.processInfo.processorCount)
            )
        }
    }

    static let empty = CPUMetrics(
        totalUsage: 0,
        userUsage: 0,
        systemUsage: 0,
        idleUsage: 1,
        cores: [],
        performanceCoreCount: 0,
        efficiencyCoreCount: 0
    )
}

// MARK: - Memory

struct MemoryMetrics: Equatable, Sendable {
    let totalBytes: UInt64
    let usedBytes: UInt64
    let activeBytes: UInt64
    let wiredBytes: UInt64
    let compressedBytes: UInt64
    let inactiveBytes: UInt64
    let freeBytes: UInt64
    let appAvailableBytes: UInt64

    var availableBytes: UInt64 {
        totalBytes > usedBytes ? (totalBytes - usedBytes) : 0
    }

    var usageRatio: Double {
        guard totalBytes > 0 else { return 0 }
        return min(max(Double(usedBytes) / Double(totalBytes), 0), 1)
    }

    static let empty = MemoryMetrics(
        totalBytes: 0,
        usedBytes: 0,
        activeBytes: 0,
        wiredBytes: 0,
        compressedBytes: 0,
        inactiveBytes: 0,
        freeBytes: 0,
        appAvailableBytes: 0
    )
}

// MARK: - Storage

struct StorageMetrics: Equatable, Sendable {
    let totalBytes: UInt64
    let usedBytes: UInt64
    let availableImportantBytes: UInt64
    let availableImmediateBytes: UInt64
    let purgeableBytes: UInt64

    var usageRatio: Double {
        guard totalBytes > 0 else { return 0 }
        return min(max(Double(usedBytes) / Double(totalBytes), 0), 1)
    }

    static let empty = StorageMetrics(
        totalBytes: 0,
        usedBytes: 0,
        availableImportantBytes: 0,
        availableImmediateBytes: 0,
        purgeableBytes: 0
    )
}

// MARK: - Thermal

enum ThermalLevel: Int, Codable, CaseIterable, Identifiable, Sendable {
    case nominal = 0
    case fair = 1
    case serious = 2
    case critical = 3

    var id: Int { rawValue }

    init(state: ProcessInfo.ThermalState) {
        switch state {
        case .nominal: self = .nominal
        case .fair: self = .fair
        case .serious: self = .serious
        case .critical: self = .critical
        @unknown default: self = .nominal
        }
    }

    var title: String {
        switch self {
        case .nominal: return L10n.tr("thermal.nominal", fallback: "Nominal")
        case .fair: return L10n.tr("thermal.fair", fallback: "Fair")
        case .serious: return L10n.tr("thermal.serious", fallback: "Serious")
        case .critical: return L10n.tr("thermal.critical", fallback: "Critical")
        }
    }

    var explanation: String {
        switch self {
        case .nominal: return L10n.tr("thermal.desc.nominal", fallback: "Operating within normal temperature range.")
        case .fair: return L10n.tr("thermal.desc.fair", fallback: "Device is slightly warm.")
        case .serious: return L10n.tr("thermal.desc.serious", fallback: "High thermal load; throttling may occur.")
        case .critical: return L10n.tr("thermal.desc.critical", fallback: "Extreme thermal state! Cool down immediately.")
        }
    }

    var symbolName: String {
        switch self {
        case .nominal: return "thermometer.low"
        case .fair: return "thermometer.medium"
        case .serious: return "thermometer.high"
        case .critical: return "flame.fill"
        }
    }
}

struct ThermalEvent: Identifiable, Equatable, Sendable {
    let id: UUID
    let timestamp: Date
    let level: ThermalLevel

    init(id: UUID = UUID(), timestamp: Date = Date(), level: ThermalLevel) {
        self.id = id
        self.timestamp = timestamp
        self.level = level
    }
}

// MARK: - Network

enum NetworkInterfaceType: String, Codable, Sendable {
    case wifi
    case cellular
    case wired
    case other
    case offline

    var title: String {
        switch self {
        case .wifi: return L10n.tr("network.interface.wifi", fallback: "Wi-Fi")
        case .cellular: return L10n.tr("network.interface.cellular", fallback: "Cellular")
        case .wired: return L10n.tr("network.interface.wired", fallback: "Ethernet")
        case .other: return L10n.tr("network.interface.other", fallback: "Connected")
        case .offline: return L10n.tr("network.interface.offline", fallback: "Offline")
        }
    }

    var symbolName: String {
        switch self {
        case .wifi: return "wifi"
        case .cellular: return "antenna.radiowaves.left.and.right"
        case .wired: return "cable.connector"
        case .other: return "network"
        case .offline: return "wifi.slash"
        }
    }
}

struct NetworkMetrics: Equatable, Sendable {
    let downloadBytesPerSec: Double
    let uploadBytesPerSec: Double
    let interfaceType: NetworkInterfaceType
    let wifiReceivedSinceBoot: UInt64
    let wifiSentSinceBoot: UInt64
    let cellularReceivedSinceBoot: UInt64
    let cellularSentSinceBoot: UInt64
    let todayDownloadBytes: UInt64
    let todayUploadBytes: UInt64
    let sessionDownloadBytes: UInt64
    let sessionUploadBytes: UInt64

    init(
        downloadBytesPerSec: Double,
        uploadBytesPerSec: Double,
        interfaceType: NetworkInterfaceType,
        wifiReceivedSinceBoot: UInt64,
        wifiSentSinceBoot: UInt64,
        cellularReceivedSinceBoot: UInt64,
        cellularSentSinceBoot: UInt64,
        todayDownloadBytes: UInt64,
        todayUploadBytes: UInt64,
        sessionDownloadBytes: UInt64 = 0,
        sessionUploadBytes: UInt64 = 0
    ) {
        self.downloadBytesPerSec = downloadBytesPerSec
        self.uploadBytesPerSec = uploadBytesPerSec
        self.interfaceType = interfaceType
        self.wifiReceivedSinceBoot = wifiReceivedSinceBoot
        self.wifiSentSinceBoot = wifiSentSinceBoot
        self.cellularReceivedSinceBoot = cellularReceivedSinceBoot
        self.cellularSentSinceBoot = cellularSentSinceBoot
        self.todayDownloadBytes = todayDownloadBytes
        self.todayUploadBytes = todayUploadBytes
        self.sessionDownloadBytes = sessionDownloadBytes
        self.sessionUploadBytes = sessionUploadBytes
    }

    var totalReceivedSinceBoot: UInt64 {
        wifiReceivedSinceBoot &+ cellularReceivedSinceBoot
    }

    var totalSentSinceBoot: UInt64 {
        wifiSentSinceBoot &+ cellularSentSinceBoot
    }

    static let empty = NetworkMetrics(
        downloadBytesPerSec: 0,
        uploadBytesPerSec: 0,
        interfaceType: .offline,
        wifiReceivedSinceBoot: 0,
        wifiSentSinceBoot: 0,
        cellularReceivedSinceBoot: 0,
        cellularSentSinceBoot: 0,
        todayDownloadBytes: 0,
        todayUploadBytes: 0,
        sessionDownloadBytes: 0,
        sessionUploadBytes: 0
    )
}

// MARK: - Device & Chip Specifications

struct DeviceSpec: Codable, Equatable, Sendable {
    let identifier: String
    let marketingName: String
    let chipName: String
    let architecture: String
    let processNode: String
    let cpuSummary: String
    let gpuSummary: String
    let neuralEngine: String
    let ramSpec: String
    let releaseYear: Int?
}

struct DeviceInfo: Equatable, Sendable {
    let identifier: String
    let marketingName: String
    let osName: String
    let osVersion: String
    let osBuild: String
    let bootDate: Date
    let uptime: TimeInterval
    let spec: DeviceSpec
    let isDatabaseMatched: Bool

    var osDisplayString: String {
        if osBuild.isEmpty {
            return "\(osName) \(osVersion)"
        }
        return "\(osName) \(osVersion) (\(osBuild))"
    }

    static let placeholder = DeviceInfo(
        identifier: "iPhone",
        marketingName: "iPhone",
        osName: "iOS",
        osVersion: "26.0",
        osBuild: "",
        bootDate: Date(),
        uptime: 0,
        spec: DeviceSpec(
            identifier: "iPhone",
            marketingName: "iPhone",
            chipName: "Apple Silicon",
            architecture: "ARM64",
            processNode: "—",
            cpuSummary: "—",
            gpuSummary: "—",
            neuralEngine: "—",
            ramSpec: "—",
            releaseYear: nil
        ),
        isDatabaseMatched: false
    )
}

// MARK: - Time Series Points

struct MetricPoint: Identifiable, Equatable, Sendable {
    let id: UUID
    let timestamp: Date
    let value: Double

    init(id: UUID = UUID(), timestamp: Date = Date(), value: Double) {
        self.id = id
        self.timestamp = timestamp
        self.value = value
    }
}

struct NetworkSamplePoint: Identifiable, Equatable, Sendable {
    let id: UUID
    let timestamp: Date
    let downloadBytesPerSec: Double
    let uploadBytesPerSec: Double

    init(id: UUID = UUID(), timestamp: Date = Date(), downloadBytesPerSec: Double, uploadBytesPerSec: Double) {
        self.id = id
        self.timestamp = timestamp
        self.downloadBytesPerSec = downloadBytesPerSec
        self.uploadBytesPerSec = uploadBytesPerSec
    }
}

// MARK: - Widget Snapshot & Daily Traffic

struct TodayTrafficRecord: Codable, Equatable, Sendable {
    var dayKey: String
    var downloadBytes: UInt64
    var uploadBytes: UInt64
}

struct WidgetSnapshot: Codable, Equatable, Sendable {
    let updatedAt: Date
    let deviceName: String
    let chipName: String
    let cpuUsage: Double
    let memoryUsage: Double
    let memoryUsedBytes: UInt64
    let memoryTotalBytes: UInt64
    let storageUsage: Double
    let storageAvailableBytes: UInt64
    let storageTotalBytes: UInt64
    let thermalLevel: ThermalLevel
    let downloadBytesPerSec: Double
    let uploadBytesPerSec: Double

    static let placeholder = WidgetSnapshot(
        updatedAt: Date(),
        deviceName: "iPhone 16 Pro",
        chipName: "Apple A18 Pro",
        cpuUsage: 0.24,
        memoryUsage: 0.62,
        memoryUsedBytes: 5_325_759_447,
        memoryTotalBytes: 8_589_934_592,
        storageUsage: 0.48,
        storageAvailableBytes: 133_143_986_176,
        storageTotalBytes: 256_000_000_000,
        thermalLevel: .nominal,
        downloadBytesPerSec: 1_572_864,
        uploadBytesPerSec: 262_144
    )
}
