import SwiftUI
import AVFoundation
import UIKit

// MARK: - Immutable Snapshot for Floating Overlay Rendering

struct FloatingOverlaySnapshot {
    let mode: FloatingOverlayMode
    let selectedGlobalMetrics: [FloatingMetricItem]
    let cpu: CPUMetrics
    let memory: MemoryMetrics
    let storage: StorageMetrics
    let thermalLevel: ThermalLevel
    let network: NetworkMetrics
    let device: DeviceInfo
    let speedUnit: SpeedUnitPreference
    let appLanguage: AppLanguage
    let timestamp: Date

    @MainActor
    init(
        mode: FloatingOverlayMode,
        selectedGlobalMetrics: [FloatingMetricItem],
        engine: SystemTelemetryEngine
    ) {
        self.mode = mode
        self.selectedGlobalMetrics = selectedGlobalMetrics.isEmpty ? FloatingMetricItem.defaultSelection : selectedGlobalMetrics
        self.cpu = engine.cpu
        self.memory = engine.memory
        self.storage = engine.storage
        self.thermalLevel = engine.thermalLevel
        self.network = engine.network
        self.device = engine.device
        self.speedUnit = engine.speedUnit
        self.appLanguage = engine.appLanguage
        self.timestamp = engine.lastUpdated
    }

    init(
        mode: FloatingOverlayMode,
        selectedGlobalMetrics: [FloatingMetricItem] = FloatingMetricItem.defaultSelection,
        cpu: CPUMetrics,
        memory: MemoryMetrics,
        storage: StorageMetrics,
        thermalLevel: ThermalLevel,
        network: NetworkMetrics,
        device: DeviceInfo,
        speedUnit: SpeedUnitPreference = .bytesPerSecond,
        appLanguage: AppLanguage = .simplifiedChinese,
        timestamp: Date = Date()
    ) {
        self.mode = mode
        self.selectedGlobalMetrics = selectedGlobalMetrics.isEmpty ? FloatingMetricItem.defaultSelection : selectedGlobalMetrics
        self.cpu = cpu
        self.memory = memory
        self.storage = storage
        self.thermalLevel = thermalLevel
        self.network = network
        self.device = device
        self.speedUnit = speedUnit
        self.appLanguage = appLanguage
        self.timestamp = timestamp
    }

    /// Even-pixel logical canvas size tailored to the active overlay mode.
    var canvasSize: CGSize {
        switch mode {
        case .global:
            let count = selectedGlobalMetrics.count
            if count <= 2 {
                return CGSize(width: 360, height: 152)
            } else if count <= 4 {
                return CGSize(width: 360, height: 204)
            } else {
                return CGSize(width: 360, height: 256)
            }
        case .device, .performance, .storage, .thermal, .network:
            return CGSize(width: 360, height: 156)
        }
    }
}

// MARK: - SwiftUI Canvas Rendered into PiP Video Frames

struct FloatingOverlayCardView: View {
    let snapshot: FloatingOverlaySnapshot

    var body: some View {
        let size = snapshot.canvasSize

        VStack(alignment: .leading, spacing: 10) {
            headerBar

            switch snapshot.mode {
            case .global:
                globalGridContent
            case .device:
                deviceContent
            case .performance:
                performanceContent
            case .storage:
                storageContent
            case .thermal:
                thermalContent
            case .network:
                networkContent
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(Color(white: 0.08))
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .environment(\.locale, snapshot.appLanguage.locale)
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 6) {
            Image(systemName: snapshot.mode.symbolName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.cyan)
            Text(snapshot.mode.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)
            Spacer(minLength: 8)
            Circle()
                .fill(.green)
                .frame(width: 6, height: 6)
            Text(MetricFormatters.timeOfDay(snapshot.timestamp))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.white.opacity(0.6))
        }
    }

    // MARK: - 1. Global Overview Grid

    private var globalGridContent: some View {
        let items = snapshot.selectedGlobalMetrics
        let columns: [GridItem] = items.count == 1
            ? [GridItem(.flexible())]
            : [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

        return LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
            ForEach(items) { item in
                globalMetricTile(item)
            }
        }
    }

    @ViewBuilder
    private func globalMetricTile(_ item: FloatingMetricItem) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: item.symbolName)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(tileTint(for: item))
                Text(item.shortTitle)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }

            switch item {
            case .cpu:
                Text(MetricFormatters.percent(snapshot.cpu.totalUsage, decimals: 1))
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(MetricTint.cpu(snapshot.cpu.totalUsage))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            case .memory:
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(MetricFormatters.percent(snapshot.memory.usageRatio, decimals: 1))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(MetricTint.memory(snapshot.memory.usageRatio))
                    Text(MetricFormatters.memory(snapshot.memory.usedBytes))
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            case .network:
                VStack(alignment: .leading, spacing: 1) {
                    Text("↓ \(MetricFormatters.speed(snapshot.network.downloadBytesPerSec, unit: snapshot.speedUnit))")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.blue)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text("↑ \(MetricFormatters.speed(snapshot.network.uploadBytesPerSec, unit: snapshot.speedUnit))")
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.green)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            case .thermal:
                Text(snapshot.thermalLevel.title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(snapshot.thermalLevel.tintColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            case .storage:
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(MetricFormatters.percent(snapshot.storage.usageRatio, decimals: 1))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(MetricTint.storage(snapshot.storage.usageRatio))
                    Text(MetricFormatters.storage(snapshot.storage.availableImportantBytes))
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            case .uptime:
                Text(MetricFormatters.uptime(snapshot.device.uptime))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func tileTint(for item: FloatingMetricItem) -> Color {
        switch item {
        case .cpu: return MetricTint.cpu(snapshot.cpu.totalUsage)
        case .memory: return MetricTint.memory(snapshot.memory.usageRatio)
        case .network: return .blue
        case .thermal: return snapshot.thermalLevel.tintColor
        case .storage: return MetricTint.storage(snapshot.storage.usageRatio)
        case .uptime: return .cyan
        }
    }

    // MARK: - 2. Device & Uptime

    private var deviceContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(snapshot.device.marketingName)
                    .font(.title3.weight(.bold))
                    .lineLimit(1)
                Spacer(minLength: 6)
                Text("\(snapshot.device.osName) \(snapshot.device.osVersion)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.cyan)
                    .lineLimit(1)
            }

            Text("\(snapshot.device.spec.chipName) · \(snapshot.device.spec.processNode)")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)

            Spacer(minLength: 0)

            HStack {
                Text(L10n.tr("device.uptime", fallback: "Uptime"))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
                Spacer()
                Text(MetricFormatters.uptime(snapshot.device.uptime))
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }
        }
    }

    // MARK: - 3. Performance (CPU + Memory)

    private var performanceContent: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Label(L10n.tr("cpu.usage_title", fallback: "CPU Usage"), systemImage: "cpu")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)

                Text(MetricFormatters.percent(snapshot.cpu.totalUsage, decimals: 1))
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(MetricTint.cpu(snapshot.cpu.totalUsage))

                ProgressView(value: snapshot.cpu.totalUsage)
                    .tint(MetricTint.cpu(snapshot.cpu.totalUsage))

                Text("\(L10n.tr("cpu.user", fallback: "User")) \(MetricFormatters.percent(snapshot.cpu.userUsage)) · \(L10n.tr("cpu.system", fallback: "System")) \(MetricFormatters.percent(snapshot.cpu.systemUsage))")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                Label(L10n.tr("memory.title", fallback: "Memory"), systemImage: "memorychip")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)

                Text(MetricFormatters.percent(snapshot.memory.usageRatio, decimals: 1))
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(MetricTint.memory(snapshot.memory.usageRatio))

                ProgressView(value: snapshot.memory.usageRatio)
                    .tint(MetricTint.memory(snapshot.memory.usageRatio))

                Text("\(MetricFormatters.memory(snapshot.memory.usedBytes)) / \(MetricFormatters.memory(snapshot.memory.totalBytes))")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    // MARK: - 4. Storage

    private var storageContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(MetricFormatters.percent(snapshot.storage.usageRatio, decimals: 1))
                    .font(.title.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(MetricTint.storage(snapshot.storage.usageRatio))
                Spacer()
                Text("\(L10n.tr("common.total", fallback: "Total")): \(MetricFormatters.storage(snapshot.storage.totalBytes))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.7))
            }

            ProgressView(value: snapshot.storage.usageRatio)
                .tint(MetricTint.storage(snapshot.storage.usageRatio))

            HStack {
                Text("\(L10n.tr("common.used", fallback: "Used")): \(MetricFormatters.storage(snapshot.storage.usedBytes))")
                Spacer()
                Text("\(L10n.tr("common.available", fallback: "Available")): \(MetricFormatters.storage(snapshot.storage.availableImportantBytes))")
            }
            .font(.caption.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.8))
        }
    }

    // MARK: - 5. Thermal State

    private var thermalContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: snapshot.thermalLevel.symbolName)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(snapshot.thermalLevel.tintColor)

                Text(snapshot.thermalLevel.title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(snapshot.thermalLevel.tintColor)

                Spacer()

                Text("\(L10n.tr("floating.metric.cpu_short", fallback: "CPU")) \(MetricFormatters.percent(snapshot.cpu.totalUsage, decimals: 1))")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.75))
            }

            ProgressView(value: Double(snapshot.thermalLevel.rawValue + 1), total: 4.0)
                .tint(snapshot.thermalLevel.tintColor)

            Text(snapshot.thermalLevel.explanation)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(2)
        }
    }

    // MARK: - 6. Network Speed

    private var networkContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Label(L10n.tr("network.download", fallback: "Download"), systemImage: "arrow.down.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.blue)
                    Text(MetricFormatters.speed(snapshot.network.downloadBytesPerSec, unit: snapshot.speedUnit))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Label(L10n.tr("network.upload", fallback: "Upload"), systemImage: "arrow.up.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.green)
                    Text(MetricFormatters.speed(snapshot.network.uploadBytesPerSec, unit: snapshot.speedUnit))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack {
                Label(snapshot.network.interfaceType.title, systemImage: snapshot.network.interfaceType.symbolName)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.cyan)
                Spacer()
                Text("↓ \(MetricFormatters.dataVolume(snapshot.network.todayDownloadBytes))  ↑ \(MetricFormatters.dataVolume(snapshot.network.todayUploadBytes))")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
    }
}

// MARK: - Hidden UIWindow Host View for AVSampleBufferDisplayLayer

struct PiPSampleBufferHostView: UIViewRepresentable {
    let displayLayer: AVSampleBufferDisplayLayer
    let onAttachedToWindow: () -> Void

    func makeUIView(context: Context) -> HostContainerView {
        let view = HostContainerView(displayLayer: displayLayer, onAttachedToWindow: onAttachedToWindow)
        return view
    }

    func updateUIView(_ uiView: HostContainerView, context: Context) {
        uiView.onAttachedToWindow = onAttachedToWindow
    }

    final class HostContainerView: UIView {
        private let displayLayer: AVSampleBufferDisplayLayer
        var onAttachedToWindow: () -> Void
        private var didNotifyAttach = false

        init(displayLayer: AVSampleBufferDisplayLayer, onAttachedToWindow: @escaping () -> Void) {
            self.displayLayer = displayLayer
            self.onAttachedToWindow = onAttachedToWindow
            super.init(frame: CGRect(x: 0, y: 0, width: 16, height: 9))
            backgroundColor = .clear
            isUserInteractionEnabled = false
            displayLayer.videoGravity = .resizeAspect
            displayLayer.preventsDisplaySleepDuringVideoPlayback = false
            layer.addSublayer(displayLayer)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            displayLayer.frame = bounds
            CATransaction.commit()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil && !didNotifyAttach {
                didNotifyAttach = true
                onAttachedToWindow()
            }
        }
    }
}
