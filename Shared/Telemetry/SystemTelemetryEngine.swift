import Foundation
import Observation

/// Central `@Observable` telemetry coordinator driving the dashboard, detail charts, and WidgetKit snapshots.
@Observable
@MainActor
final class SystemTelemetryEngine {
    // MARK: - Live Metrics
    private(set) var cpu: CPUMetrics = .empty
    private(set) var memory: MemoryMetrics = .empty
    private(set) var storage: StorageMetrics = .empty
    private(set) var thermalLevel: ThermalLevel = .nominal
    private(set) var network: NetworkMetrics = .empty
    private(set) var device: DeviceInfo = .placeholder
    private(set) var lastUpdated: Date = Date()
    private(set) var isRunning: Bool = false

    // MARK: - 60-Sample Rolling History
    private var cpuBuffer = RingBuffer<MetricPoint>(capacity: 60)
    private var memoryBuffer = RingBuffer<MetricPoint>(capacity: 60)
    private var networkBuffer = RingBuffer<NetworkSamplePoint>(capacity: 60)

    var cpuHistory: [MetricPoint] { cpuBuffer.elements }
    var memoryHistory: [MetricPoint] { memoryBuffer.elements }
    var networkHistory: [NetworkSamplePoint] { networkBuffer.elements }

    // MARK: - Session Peaks & Thermal Event Log
    private(set) var peakCPUUsage: Double = 0
    private(set) var peakMemoryUsage: Double = 0
    private(set) var peakDownloadBytesPerSec: Double = 0
    private(set) var peakUploadBytesPerSec: Double = 0
    private(set) var thermalEvents: [ThermalEvent] = []

    // MARK: - Preferences
    var refreshInterval: RefreshIntervalOption {
        didSet {
            store.saveRefreshInterval(refreshInterval)
            if isRunning {
                restartTimer()
            }
        }
    }

    var speedUnit: SpeedUnitPreference {
        didSet {
            store.saveSpeedUnit(speedUnit)
            onMetricsUpdated?()
        }
    }

    var appLanguage: AppLanguage {
        didSet {
            store.saveAppLanguage(appLanguage)
            L10n.setLanguage(appLanguage)
            store.reloadWidgets()
            onMetricsUpdated?()
        }
    }

    // MARK: - Live Update Hook (used by Floating Window PiP)
    @ObservationIgnored var onMetricsUpdated: (() -> Void)?

    // MARK: - Private Services
    @ObservationIgnored private let cpuMonitor = CPUMonitor()
    @ObservationIgnored private let memoryMonitor = MemoryMonitor()
    @ObservationIgnored private let networkMonitor: NetworkMonitor
    @ObservationIgnored private let store: SharedSnapshotStore

    @ObservationIgnored nonisolated(unsafe) private var samplingTask: Task<Void, Never>?
    @ObservationIgnored nonisolated(unsafe) private var thermalObserver: NSObjectProtocol?
    @ObservationIgnored private var tickCount: Int = 0

    init(store: SharedSnapshotStore = .shared) {
        self.store = store
        self.networkMonitor = NetworkMonitor(store: store)
        self.refreshInterval = store.loadRefreshInterval()
        self.speedUnit = store.loadSpeedUnit()
        let savedLanguage = store.loadAppLanguage()
        self.appLanguage = savedLanguage
        L10n.setLanguage(savedLanguage)

        let initialThermal = ThermalMonitor.currentLevel()
        self.thermalLevel = initialThermal
        self.thermalEvents = [ThermalEvent(timestamp: Date(), level: initialThermal)]
        self.device = DeviceMonitor.readDeviceInfo()
        self.storage = StorageMonitor.sample()
        self.memory = memoryMonitor.sample()
        self.cpu = cpuMonitor.sample()

        observeThermalNotifications()
    }

    deinit {
        samplingTask?.cancel()
        if let thermalObserver {
            NotificationCenter.default.removeObserver(thermalObserver)
        }
    }

    // MARK: - Lifecycle

    func start() {
        guard !isRunning else { return }
        isRunning = true
        networkMonitor.startPathMonitoring()
        sampleNow(forceStorage: true, reloadWidget: false)
        restartTimer()
    }

    func stop() {
        isRunning = false
        samplingTask?.cancel()
        samplingTask = nil
        persistWidgetSnapshot(reloadWidget: true)
    }

    func togglePause() {
        if isRunning {
            stop()
        } else {
            start()
        }
    }

    func resetSessionMetrics() {
        peakCPUUsage = cpu.totalUsage
        peakMemoryUsage = memory.usageRatio
        peakDownloadBytesPerSec = network.downloadBytesPerSec
        peakUploadBytesPerSec = network.uploadBytesPerSec
        thermalEvents = [ThermalEvent(timestamp: Date(), level: thermalLevel)]
        networkMonitor.resetTodayTraffic()
        network = networkMonitor.sample()
    }

    // MARK: - Sampling Loop

    private func restartTimer() {
        samplingTask?.cancel()
        let interval = refreshInterval.rawValue
        samplingTask = Task { [weak self] in
            while !Task.isCancelled {
                let nanos = UInt64(max(0.25, interval) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: nanos)
                guard !Task.isCancelled else { break }
                self?.sampleNow(forceStorage: false, reloadWidget: false)
            }
        }
    }

    func sampleNow(forceStorage: Bool = false, reloadWidget: Bool = false) {
        let now = Date()
        tickCount += 1

        let nextCPU = cpuMonitor.sample()
        let nextMemory = memoryMonitor.sample()
        let nextNetwork = networkMonitor.sample(now: now)
        let nextThermal = ThermalMonitor.currentLevel()

        cpu = nextCPU
        memory = nextMemory
        network = nextNetwork
        lastUpdated = now

        if nextThermal != thermalLevel {
            thermalLevel = nextThermal
            recordThermalEvent(nextThermal, at: now)
        }

        // Refresh storage & device uptime periodically (every 5 ticks or when forced) to minimize I/O.
        if forceStorage || tickCount % 5 == 0 {
            storage = StorageMonitor.sample()
        }

        // Keep uptime live every second without re-parsing JSON.
        device = DeviceInfo(
            identifier: device.identifier,
            marketingName: device.marketingName,
            osName: device.osName,
            osVersion: device.osVersion,
            osBuild: device.osBuild,
            bootDate: device.bootDate,
            uptime: max(0, now.timeIntervalSince(device.bootDate)),
            spec: device.spec,
            isDatabaseMatched: device.isDatabaseMatched
        )

        // Update rolling buffers
        cpuBuffer.append(MetricPoint(timestamp: now, value: nextCPU.totalUsage))
        memoryBuffer.append(MetricPoint(timestamp: now, value: nextMemory.usageRatio))
        networkBuffer.append(
            NetworkSamplePoint(
                timestamp: now,
                downloadBytesPerSec: nextNetwork.downloadBytesPerSec,
                uploadBytesPerSec: nextNetwork.uploadBytesPerSec
            )
        )

        // Update session peaks
        peakCPUUsage = max(peakCPUUsage, nextCPU.totalUsage)
        peakMemoryUsage = max(peakMemoryUsage, nextMemory.usageRatio)
        peakDownloadBytesPerSec = max(peakDownloadBytesPerSec, nextNetwork.downloadBytesPerSec)
        peakUploadBytesPerSec = max(peakUploadBytesPerSec, nextNetwork.uploadBytesPerSec)

        // Persist lightweight snapshot for WidgetKit every 10 ticks or on explicit reload.
        if reloadWidget || tickCount % 10 == 0 {
            persistWidgetSnapshot(reloadWidget: reloadWidget)
        }

        onMetricsUpdated?()
    }

    private func persistWidgetSnapshot(reloadWidget: Bool) {
        let snapshot = WidgetSnapshot(
            updatedAt: lastUpdated,
            deviceName: device.marketingName,
            chipName: device.spec.chipName,
            cpuUsage: cpu.totalUsage,
            memoryUsage: memory.usageRatio,
            memoryUsedBytes: memory.usedBytes,
            memoryTotalBytes: memory.totalBytes,
            storageUsage: storage.usageRatio,
            storageAvailableBytes: storage.availableImportantBytes,
            storageTotalBytes: storage.totalBytes,
            thermalLevel: thermalLevel,
            downloadBytesPerSec: network.downloadBytesPerSec,
            uploadBytesPerSec: network.uploadBytesPerSec
        )
        store.saveSnapshot(snapshot, reloadWidget: reloadWidget)
    }

    private func observeThermalNotifications() {
        thermalObserver = NotificationCenter.default.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let level = ThermalMonitor.currentLevel()
                if level != self.thermalLevel {
                    self.thermalLevel = level
                    self.recordThermalEvent(level, at: Date())
                }
            }
        }
    }

    private func recordThermalEvent(_ level: ThermalLevel, at date: Date) {
        thermalEvents.insert(ThermalEvent(timestamp: date, level: level), at: 0)
        if thermalEvents.count > 30 {
            thermalEvents.removeLast(thermalEvents.count - 30)
        }
    }
}
