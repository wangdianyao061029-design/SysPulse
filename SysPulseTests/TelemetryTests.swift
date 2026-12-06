import XCTest
@testable import SysPulse

final class TelemetryTests: XCTestCase {

    // MARK: - RingBuffer

    func testRingBufferMaintainsFixedCapacityFIFO() {
        var buffer = RingBuffer<Int>(capacity: 3)
        buffer.append(1)
        buffer.append(2)
        buffer.append(3)
        buffer.append(4)
        buffer.append(5)

        XCTAssertEqual(buffer.count, 3)
        XCTAssertEqual(buffer.elements, [3, 4, 5])
        XCTAssertEqual(buffer.latest, 5)

        buffer.removeAll()
        XCTAssertTrue(buffer.isEmpty)
    }

    // MARK: - CPU Calculation & UInt32 Wraparound

    func testCPUUsageCalculationAndWraparound() {
        let prev = [
            CPUMonitor.CoreTicks(user: UInt32.max - 10, system: 100, idle: 1000, nice: 0),
            CPUMonitor.CoreTicks(user: 500, system: 200, idle: 300, nice: 0)
        ]
        let curr = [
            // Core 0: user +30 (wrapped past UInt32.max), system +20, idle +50 => 50% total
            CPUMonitor.CoreTicks(user: 19, system: 120, idle: 1050, nice: 0),
            // Core 1: user +60, system +20, idle +20 => 80% total
            CPUMonitor.CoreTicks(user: 560, system: 220, idle: 320, nice: 0)
        ]

        let metrics = CPUMonitor.computeMetrics(
            previous: prev,
            current: curr,
            performanceCoreCount: 1,
            efficiencyCoreCount: 1,
            kindResolver: { index, _ in index == 0 ? .efficiency : .performance }
        )

        XCTAssertEqual(metrics.cores.count, 2)
        XCTAssertEqual(metrics.cores[0].kind, .efficiency)
        XCTAssertEqual(metrics.cores[1].kind, .performance)
        XCTAssertEqual(metrics.cores[0].totalUsage, 0.50, accuracy: 0.001)
        XCTAssertEqual(metrics.cores[1].totalUsage, 0.80, accuracy: 0.001)
        XCTAssertEqual(metrics.totalUsage, 0.65, accuracy: 0.001)
    }

    // MARK: - Network Delta Wraparound & Reset Spike Filtering

    func testNetworkDeltaHandlesWraparoundAndFiltersResetSpikes() {
        let prev: [String: NetworkMonitor.InterfaceByteCounters] = [
            "en0": .init(rxBytes: UInt32.max - 100, txBytes: 1000),
            "pdp_ip0": .init(rxBytes: 3_500_000_000, txBytes: 5000)
        ]
        let curr: [String: NetworkMonitor.InterfaceByteCounters] = [
            // en0 wraps cleanly by +200 rx and +500 tx
            "en0": .init(rxBytes: 99, txBytes: 1500),
            // pdp_ip0 reset to 10 -> unsigned delta is ~794M? wait: 10 &- 3_500_000_000 = 794_967_306;
            // simulate a huge bogus spike > 1.5GB (e.g. counter jumped backward by 2GB -> delta ~2.29GB)
            "pdp_ip0": .init(rxBytes: 1_000_000_000, txBytes: 5200)
        ]

        let (rx, tx) = NetworkMonitor.computeDeltas(previous: prev, current: curr)
        // en0 rx delta = 200; pdp_ip0 rx delta = 1_000_000_000 &- 3_500_000_000 = 1_794_967_296 (> 1.5GB filtered!)
        XCTAssertEqual(rx, 200)
        // en0 tx delta = 500; pdp_ip0 tx delta = 200
        XCTAssertEqual(tx, 700)
    }

    // MARK: - Offline Device Specs & Dynamic Fallback

    func testDeviceSpecRepositoryMatchAndFallback() {
        let repo = DeviceSpecRepository.shared

        let matchedResult = repo.lookup(identifier: "iPhone17,1")
        XCTAssertTrue(matchedResult.matched)
        XCTAssertEqual(matchedResult.spec.marketingName, "iPhone 16 Pro")
        XCTAssertEqual(matchedResult.spec.chipName, "Apple A18 Pro")

        let fallbackResult = repo.lookup(identifier: "iPhone99,9")
        XCTAssertFalse(fallbackResult.matched)
        XCTAssertEqual(fallbackResult.spec.identifier, "iPhone99,9")
        XCTAssertEqual(fallbackResult.spec.chipName, "Apple Silicon")
    }

    // MARK: - Formatters

    func testSpeedFormattingUnits() {
        XCTAssertEqual(MetricFormatters.speed(512, unit: .bytesPerSecond), "512 B/s")
        XCTAssertEqual(MetricFormatters.speed(2048, unit: .bytesPerSecond), "2.0 KB/s")
        XCTAssertEqual(MetricFormatters.speed(1_048_576, unit: .bytesPerSecond), "1.00 MB/s")
        XCTAssertEqual(MetricFormatters.speed(125_000, unit: .bitsPerSecond), "1.00 Mbps")
    }

    func testPercentClamping() {
        XCTAssertEqual(MetricFormatters.percent(-0.2, decimals: 0), "0%")
        XCTAssertEqual(MetricFormatters.percent(0.456, decimals: 1), "45.6%")
        XCTAssertEqual(MetricFormatters.percent(1.8, decimals: 0), "100%")
    }

    // MARK: - SharedSnapshotStore

    func testSharedSnapshotStoreRoundTrip() {
        let suite = "com.syspulse.tests.\(UUID().uuidString)"
        let store = SharedSnapshotStore(suiteName: suite)
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

        let snapshot = WidgetSnapshot.placeholder
        store.saveSnapshot(snapshot, reloadWidget: false)
        let loaded = store.loadSnapshot()

        XCTAssertEqual(loaded?.deviceName, snapshot.deviceName)
        XCTAssertEqual(loaded?.chipName, snapshot.chipName)
        XCTAssertEqual(loaded?.thermalLevel, snapshot.thermalLevel)
        XCTAssertEqual(loaded?.memoryTotalBytes, snapshot.memoryTotalBytes)
    }

    // MARK: - In-App Language Persistence & Runtime Switching

    func testAppLanguagePersistenceAndLiveL10nSwitch() {
        let suite = "com.syspulse.tests.lang.\(UUID().uuidString)"
        let store = SharedSnapshotStore(suiteName: suite)
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

        let originalLanguage = L10n.activeLanguage
        defer { L10n.setLanguage(originalLanguage) }

        store.saveAppLanguage(.english)
        XCTAssertEqual(store.loadAppLanguage(), .english)

        store.saveAppLanguage(.simplifiedChinese)
        XCTAssertEqual(store.loadAppLanguage(), .simplifiedChinese)

        L10n.setLanguage(.simplifiedChinese)
        XCTAssertEqual(L10n.tr("tab.home", fallback: "Home"), "首页")
        XCTAssertEqual(L10n.tr("tab.about", fallback: "About"), "关于")

        L10n.setLanguage(.english)
        XCTAssertEqual(L10n.tr("tab.home", fallback: "Home"), "Home")
        XCTAssertEqual(L10n.tr("tab.about", fallback: "About"), "About")
    }
}
