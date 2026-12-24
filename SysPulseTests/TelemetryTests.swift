import XCTest
import SwiftUI
import UIKit
import AVKit
import AVFoundation
import CoreMedia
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

    func testMemoryGBFormatting() {
        XCTAssertEqual(MetricFormatters.memoryGB(0), "0.00 GB")
        XCTAssertEqual(MetricFormatters.memoryGB(1_073_741_824), "1.00 GB")
        XCTAssertEqual(MetricFormatters.memoryGB(1_632_087_572), "1.52 GB")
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
        XCTAssertEqual(L10n.tr("cpu.usage_title", fallback: "CPU Usage"), "CPU 占用率")
        XCTAssertEqual(L10n.tr("floating.section.title", fallback: "Global Floating Window"), "全局悬浮窗")
        XCTAssertEqual(L10n.tr("floating.global_card.title", fallback: "Global Monitor (Live)"), "全局监控（实时）")
        XCTAssertEqual(L10n.tr("floating.network.session_total", fallback: "Session Total"), "本次累计")

        L10n.setLanguage(.english)
        XCTAssertEqual(L10n.tr("tab.home", fallback: "Home"), "Home")
        XCTAssertEqual(L10n.tr("tab.about", fallback: "About"), "About")
        XCTAssertEqual(L10n.tr("cpu.usage_title", fallback: "CPU Usage"), "CPU Usage")
        XCTAssertEqual(L10n.tr("floating.section.title", fallback: "Global Floating Window"), "Global Floating Window")
        XCTAssertEqual(L10n.tr("floating.global_card.title", fallback: "Global Monitor (Live)"), "Global Monitor (Live)")
        XCTAssertEqual(L10n.tr("floating.network.session_total", fallback: "Session Total"), "Session Total")
    }

    // MARK: - Floating Window Metrics Persistence

    func testFloatingMetricsPersistenceRoundTripAndNonEmptyGuard() {
        let suite = "com.syspulse.tests.floating.\(UUID().uuidString)"
        let store = SharedSnapshotStore(suiteName: suite)
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

        XCTAssertEqual(store.loadFloatingMetrics(), FloatingMetricItem.defaultSelection)

        store.saveFloatingMetrics([.uptime, .cpu, .storage])
        // Always preserved in canonical display order
        XCTAssertEqual(store.loadFloatingMetrics(), [.cpu, .storage, .uptime])

        // Empty save falls back safely to defaults
        store.saveFloatingMetrics([])
        XCTAssertEqual(store.loadFloatingMetrics(), FloatingMetricItem.defaultSelection)
    }

    // MARK: - Native CPU & Memory Circular Gauge Anti-Truncation Verification (iOS 26 Simulator)

    @MainActor
    func testPercentageCircularGaugeDoesNotTruncateDecimalPercentages() {
        // CPU Gauge cases
        let img133 = renderGaugeRGBA(usage: 0.133, tint: .blue, symbol: "cpu", label: "13.3%")
        let img138 = renderGaugeRGBA(usage: 0.133, tint: .blue, symbol: "cpu", label: "13.8%")
        let img133X = renderGaugeRGBA(usage: 0.133, tint: .blue, symbol: "cpu", label: "13.3X")
        XCTAssertGreaterThan(
            differingPixelCount(img133, img138), 20,
            "Decimal digit in 13.3% must render visibly without truncating to 13...."
        )
        XCTAssertGreaterThan(
            differingPixelCount(img133, img133X), 20,
            "Trailing percent sign in 13.3% must render visibly without ellipsis truncation"
        )

        // Memory Gauge cases
        let img694 = renderGaugeRGBA(usage: 0.694, tint: .indigo, symbol: "memorychip", label: "69.4%")
        let img699 = renderGaugeRGBA(usage: 0.694, tint: .indigo, symbol: "memorychip", label: "69.9%")
        let img694X = renderGaugeRGBA(usage: 0.694, tint: .indigo, symbol: "memorychip", label: "69.4X")
        XCTAssertGreaterThan(
            differingPixelCount(img694, img699), 20,
            "Decimal digit in Memory 69.4% must render visibly without truncating"
        )
        XCTAssertGreaterThan(
            differingPixelCount(img694, img694X), 20,
            "Trailing percent sign in Memory 69.4% must render visibly without ellipsis truncation"
        )

        // Worst-case 6-character 100.0%
        let img100 = renderGaugeRGBA(usage: 1.0, tint: .red, symbol: "memorychip", label: "100.0%")
        let img100X = renderGaugeRGBA(usage: 1.0, tint: .red, symbol: "memorychip", label: "100.0X")
        XCTAssertGreaterThan(
            differingPixelCount(img100, img100X), 20,
            "Trailing percent sign in 100.0% must render visibly without ellipsis truncation"
        )
    }

    // MARK: - PiP Floating Window Frame & Silent Keep-Alive Verification

    @MainActor
    func testFloatingSampleBufferConverterRendersAllModesAtUnifiedSize() {
        let sampleCores: [CPUCoreUsage] = [
            CPUCoreUsage(id: 0, kind: .performance, userUsage: 0.25, systemUsage: 0.08),
            CPUCoreUsage(id: 1, kind: .performance, userUsage: 0.20, systemUsage: 0.07),
            CPUCoreUsage(id: 2, kind: .efficiency, userUsage: 0.14, systemUsage: 0.05),
            CPUCoreUsage(id: 3, kind: .efficiency, userUsage: 0.12, systemUsage: 0.04),
            CPUCoreUsage(id: 4, kind: .efficiency, userUsage: 0.10, systemUsage: 0.04),
            CPUCoreUsage(id: 5, kind: .efficiency, userUsage: 0.09, systemUsage: 0.03)
        ]
        let sampleCPU = CPUMetrics(
            totalUsage: 0.246,
            userUsage: 0.182,
            systemUsage: 0.064,
            idleUsage: 0.754,
            cores: sampleCores,
            performanceCoreCount: 2,
            efficiencyCoreCount: 4
        )
        let sampleMem = MemoryMetrics(
            totalBytes: 8_020_000_000,
            usedBytes: 5_565_000_000,
            activeBytes: 2_600_000_000,
            wiredBytes: 1_500_000_000,
            compressedBytes: 1_465_000_000,
            inactiveBytes: 1_800_000_000,
            freeBytes: 655_000_000,
            appAvailableBytes: 2_400_000_000
        )
        let sampleStorage = StorageMetrics(
            totalBytes: 256_000_000_000,
            usedBytes: 163_840_000_000,
            availableImportantBytes: 92_160_000_000,
            availableImmediateBytes: 80_000_000_000,
            purgeableBytes: 12_160_000_000
        )
        let sampleNet = NetworkMetrics(
            downloadBytesPerSec: 1_940_000,
            uploadBytesPerSec: 256_000,
            interfaceType: .wifi,
            wifiReceivedSinceBoot: 5_000_000_000,
            wifiSentSinceBoot: 900_000_000,
            cellularReceivedSinceBoot: 0,
            cellularSentSinceBoot: 0,
            todayDownloadBytes: 1_250_000_000,
            todayUploadBytes: 185_000_000,
            sessionDownloadBytes: 186_200_000,
            sessionUploadBytes: 12_400_000
        )

        XCTAssertEqual(FloatingOverlaySnapshot.unifiedCanvasSize, CGSize(width: 561, height: 319))
        let expectedSize = CGSize(
            width: FloatingOverlaySnapshot.unifiedCanvasSize.width * 2,
            height: FloatingOverlaySnapshot.unifiedCanvasSize.height * 2
        )
        XCTAssertEqual(expectedSize, CGSize(width: 1122, height: 638))

        let globalConfigs: [[FloatingMetricItem]] = [
            [.cpu],
            FloatingMetricItem.defaultSelection,
            FloatingMetricItem.allCases
        ]

        for metrics in globalConfigs {
            for scheme in [ColorScheme.light, ColorScheme.dark] {
                let snap = FloatingOverlaySnapshot(
                    mode: .global,
                    selectedGlobalMetrics: metrics,
                    colorScheme: scheme,
                    cpu: sampleCPU,
                    memory: sampleMem,
                    storage: sampleStorage,
                    thermalLevel: .nominal,
                    network: sampleNet,
                    device: .placeholder
                )
                verifyValidSampleBuffer(for: snap, expectedSize: expectedSize)
            }
        }

        for mode in FloatingOverlayMode.allCases where mode != .global {
            let snap = FloatingOverlaySnapshot(
                mode: mode,
                colorScheme: .light,
                cpu: sampleCPU,
                memory: sampleMem,
                storage: sampleStorage,
                thermalLevel: .fair,
                network: sampleNet,
                device: .placeholder
            )
            verifyValidSampleBuffer(for: snap, expectedSize: expectedSize)
        }
    }

    @MainActor
    func testFloatingOverlayAdaptsBackgroundToLightAndDarkMode() {
        let lightSnap = FloatingOverlaySnapshot(
            mode: .global,
            colorScheme: .light,
            cpu: .empty,
            memory: .empty,
            storage: .empty,
            thermalLevel: .nominal,
            network: .empty,
            device: .placeholder
        )
        let darkSnap = FloatingOverlaySnapshot(
            mode: .global,
            colorScheme: .dark,
            cpu: .empty,
            memory: .empty,
            storage: .empty,
            thermalLevel: .nominal,
            network: .empty,
            device: .placeholder
        )

        let lightLuminance = cornerPixelLuminance(for: lightSnap)
        let darkLuminance = cornerPixelLuminance(for: darkSnap)

        XCTAssertGreaterThan(lightLuminance, 200, "Light mode floating window must render bright system background")
        XCTAssertLessThan(darkLuminance, 50, "Dark mode floating window must render dark system background")
    }

    @MainActor
    func testFloatingWindowManagerUsesFiniteNonLivestreamTimeRange() {
        let manager = FloatingWindowManager()
        let range = manager.currentFinitePlaybackTimeRange()
        XCTAssertTrue(range.start.isNumeric)
        XCTAssertTrue(range.duration.isNumeric)
        XCTAssertFalse(range.duration.isIndefinite)
        XCTAssertFalse(range.duration.isPositiveInfinity)
        XCTAssertGreaterThanOrEqual(range.duration.seconds, 86_400.0)
    }

    @MainActor
    func testFloatingWindowManagerAppliesMinimalPlaybackControlsStyleSafely() {
        let manager = FloatingWindowManager()
        let contentSource = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: manager.displayLayer,
            playbackDelegate: manager
        )
        // Ensure Media SampleBuffer PiP source is used (not VideoCall PiP, which closes on single tap).
        XCTAssertTrue(contentSource.sampleBufferDisplayLayer === manager.displayLayer)
        XCTAssertTrue(contentSource.sampleBufferPlaybackDelegate === manager)

        let controller = AVPictureInPictureController(contentSource: contentSource)
        controller.requiresLinearPlayback = true
        FloatingWindowManager.applyMinimalPlaybackControlsStyle(to: controller)

        if AVPictureInPictureController.isPictureInPictureSupported(), let attachedSource = controller.contentSource {
            XCTAssertTrue(attachedSource.sampleBufferDisplayLayer === manager.displayLayer)
        }
        if controller.responds(to: NSSelectorFromString("controlsStyle")) {
            XCTAssertEqual(
                controller.value(forKey: "controlsStyle") as? Int,
                1,
                "controlsStyle should be set to 1 to hide play/pause & progress bar while preserving tap-to-reveal and Close/Restore buttons"
            )
        }
    }

    @MainActor
    private func cornerPixelLuminance(for snapshot: FloatingOverlaySnapshot) -> Double {
        let renderer = ImageRenderer(content: FloatingOverlayCardView(snapshot: snapshot))
        renderer.scale = 2.0
        renderer.isOpaque = true
        guard let cgImage = renderer.cgImage else {
            XCTFail("Failed to render FloatingOverlayCardView")
            return -1
        }
        var pixel = [UInt8](repeating: 0, count: 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            XCTFail("Failed to create 1x1 sampling context")
            return -1
        }
        // Draw top-left corner background region into the 1x1 sampling context
        context.draw(cgImage, in: CGRect(x: -4, y: -(cgImage.height - 5), width: cgImage.width, height: cgImage.height))
        return (Double(pixel[0]) + Double(pixel[1]) + Double(pixel[2])) / 3.0
    }

    @MainActor
    private func verifyValidSampleBuffer(for snapshot: FloatingOverlaySnapshot, expectedSize: CGSize) {
        guard let output = FloatingSampleBufferConverter.makeSampleBuffer(from: snapshot) else {
            XCTFail("Expected non-nil CMSampleBuffer for mode \(snapshot.mode)")
            return
        }
        XCTAssertTrue(CMSampleBufferIsValid(output.buffer))
        XCTAssertTrue(CMSampleBufferDataIsReady(output.buffer))
        XCTAssertEqual(output.pixelSize, expectedSize, "Mode \(snapshot.mode) must match unified Global Floating Window size")

        if let attachments = CMSampleBufferGetSampleAttachmentsArray(output.buffer, createIfNecessary: false),
           CFArrayGetCount(attachments) > 0,
           let rawDict = CFArrayGetValueAtIndex(attachments, 0) {
            let dict = unsafeBitCast(rawDict, to: CFDictionary.self)
            let key = Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque()
            XCTAssertNotNil(CFDictionaryGetValue(dict, key))
        } else {
            XCTFail("Missing DisplayImmediately attachment on CMSampleBuffer")
        }
    }

    func testSilentWAVFactoryProducesPlayableAudioData() throws {
        let wav = SilentAudioFactory.makeSilentWAVData()
        XCTAssertEqual(wav.count, 44 + 16_000)
        XCTAssertEqual(String(decoding: wav.prefix(4), as: UTF8.self), "RIFF")
        XCTAssertEqual(String(decoding: wav[8..<12], as: UTF8.self), "WAVE")
        let player = try AVAudioPlayer(data: wav)
        XCTAssertEqual(player.duration, 1.0, accuracy: 0.05)
    }

    @MainActor
    private func renderGaugeRGBA(usage: Double, tint: Color, symbol: String, label: String) -> [UInt8] {
        let view = PercentageCircularGauge(
            usage: usage,
            tint: tint,
            systemImage: symbol,
            labelOverride: label
        )
        .frame(width: 80, height: 80)
        .background(Color.white)
        .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3.0
        guard let cgImage = renderer.cgImage else {
            XCTFail("Failed to render PercentageCircularGauge for \(label)")
            return []
        }
        let width = cgImage.width
        let height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            XCTFail("Failed to create bitmap context")
            return []
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return pixels
    }

    private func differingPixelCount(_ lhs: [UInt8], _ rhs: [UInt8]) -> Int {
        guard lhs.count == rhs.count, !lhs.isEmpty else { return -1 }
        var count = 0
        var i = 0
        while i + 3 < lhs.count {
            let dr = abs(Int(lhs[i]) - Int(rhs[i]))
            let dg = abs(Int(lhs[i + 1]) - Int(rhs[i + 1]))
            let db = abs(Int(lhs[i + 2]) - Int(rhs[i + 2]))
            if dr + dg + db > 30 {
                count += 1
            }
            i += 4
        }
        return count
    }
}
