import SwiftUI
import AVFoundation
import UIKit

// MARK: - Immutable Snapshot for Floating Overlay Rendering

struct FloatingOverlaySnapshot {
    /// Unified canvas size shared by Global and every individual module floating window.
    static let unifiedCanvasSize = CGSize(width: 360, height: 204)

    let mode: FloatingOverlayMode
    let selectedGlobalMetrics: [FloatingMetricItem]
    let colorScheme: ColorScheme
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
        colorScheme: ColorScheme,
        engine: SystemTelemetryEngine
    ) {
        self.mode = mode
        self.selectedGlobalMetrics = selectedGlobalMetrics.isEmpty ? FloatingMetricItem.defaultSelection : selectedGlobalMetrics
        self.colorScheme = colorScheme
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
        colorScheme: ColorScheme = .light,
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
        self.colorScheme = colorScheme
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

    var canvasSize: CGSize {
        Self.unifiedCanvasSize
    }
}

// MARK: - System Light/Dark Resolved Palette Helper (Deterministic inside ImageRenderer)

private struct AdaptiveOverlayPalette {
    let scheme: ColorScheme

    private func resolve(_ uiColor: UIColor) -> Color {
        let traits = UITraitCollection(userInterfaceStyle: scheme == .dark ? .dark : .light)
        return Color(uiColor: uiColor.resolvedColor(with: traits))
    }

    var canvasBackground: Color {
        scheme == .dark
            ? resolve(.systemBackground)
            : resolve(.systemGroupedBackground)
    }

    var tileBackground: Color {
        scheme == .dark
            ? resolve(.secondarySystemBackground)
            : resolve(.secondarySystemGroupedBackground)
    }

    var primaryText: Color {
        resolve(.label)
    }

    var secondaryText: Color {
        resolve(.secondaryLabel)
    }

    var tertiaryText: Color {
        resolve(.tertiaryLabel)
    }

    var separator: Color {
        resolve(.separator)
    }

    var accentBlue: Color {
        resolve(.systemBlue)
    }

    var accentGreen: Color {
        resolve(.systemGreen)
    }

    var accentIndigo: Color {
        resolve(.systemIndigo)
    }

    var accentCyan: Color {
        resolve(.systemCyan)
    }

    var accentOrange: Color {
        resolve(.systemOrange)
    }

    var accentPink: Color {
        resolve(.systemPink)
    }

    var accentTeal: Color {
        resolve(.systemTeal)
    }
}

// MARK: - SwiftUI Canvas Rendered into PiP Frames (Unified Size, Native Light/Dark Style)

struct FloatingOverlayCardView: View {
    let snapshot: FloatingOverlaySnapshot

    private var palette: AdaptiveOverlayPalette {
        AdaptiveOverlayPalette(scheme: snapshot.colorScheme)
    }

    var body: some View {
        let size = snapshot.canvasSize

        VStack(alignment: .leading, spacing: 10) {
            headerBar

            Group {
                switch snapshot.mode {
                case .global:
                    globalGridContent
                case .device:
                    deviceContent
                case .cpu:
                    cpuContent
                case .memory:
                    memoryContent
                case .storage:
                    storageContent
                case .thermal:
                    thermalContent
                case .network:
                    networkContent
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(palette.canvasBackground)
        .foregroundStyle(palette.primaryText)
        .environment(\.colorScheme, snapshot.colorScheme)
        .environment(\.locale, snapshot.appLanguage.locale)
    }

    // MARK: - Header (Calm Native Card Header — No Livestream Dot)

    private var headerBar: some View {
        HStack(spacing: 6) {
            Image(systemName: snapshot.mode.symbolName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.accentBlue)
            Text(snapshot.mode.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.secondaryText)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(MetricFormatters.timeOfDay(snapshot.timestamp))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(palette.tertiaryText)
        }
    }

    // MARK: - 1. Global Overview Grid (Adaptive 1~6 items inside unified 360x204)

    private var globalGridContent: some View {
        let items = snapshot.selectedGlobalMetrics
        let columnCount = items.count == 1 ? 1 : (items.count <= 4 ? 2 : 3)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: columnCount)
        let compact = items.count > 4

        return LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(items) { item in
                globalMetricTile(item, compact: compact)
            }
        }
    }

    @ViewBuilder
    private func globalMetricTile(_ item: FloatingMetricItem, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 2 : 4) {
            HStack(spacing: 4) {
                Image(systemName: item.symbolName)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(tileTint(for: item))
                Text(item.shortTitle)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
            }

            switch item {
            case .cpu:
                Text(MetricFormatters.percent(snapshot.cpu.totalUsage, decimals: 1))
                    .font((compact ? Font.headline : Font.title3).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(MetricTint.cpu(snapshot.cpu.totalUsage))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            case .memory:
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(MetricFormatters.percent(snapshot.memory.usageRatio, decimals: 1))
                        .font((compact ? Font.headline : Font.title3).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(MetricTint.memory(snapshot.memory.usageRatio))
                    if !compact {
                        Text(MetricFormatters.memory(snapshot.memory.usedBytes))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(palette.secondaryText)
                            .lineLimit(1)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            case .network:
                VStack(alignment: .leading, spacing: 1) {
                    Text("↓ \(MetricFormatters.speed(snapshot.network.downloadBytesPerSec, unit: snapshot.speedUnit))")
                        .font((compact ? Font.caption2 : Font.caption).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(palette.accentBlue)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("↑ \(MetricFormatters.speed(snapshot.network.uploadBytesPerSec, unit: snapshot.speedUnit))")
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.accentGreen)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            case .thermal:
                Text(snapshot.thermalLevel.title)
                    .font((compact ? Font.subheadline : Font.headline).weight(.bold))
                    .foregroundStyle(snapshot.thermalLevel.tintColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            case .storage:
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(MetricFormatters.percent(snapshot.storage.usageRatio, decimals: 1))
                        .font((compact ? Font.headline : Font.title3).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(MetricTint.storage(snapshot.storage.usageRatio))
                    if !compact {
                        Text(MetricFormatters.storage(snapshot.storage.availableImportantBytes))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(palette.secondaryText)
                            .lineLimit(1)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            case .uptime:
                Text(MetricFormatters.uptime(snapshot.device.uptime))
                    .font((compact ? Font.caption : Font.subheadline).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, minHeight: compact ? 58 : 66, alignment: .leading)
        .padding(.horizontal, compact ? 8 : 10)
        .padding(.vertical, compact ? 6 : 8)
        .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func tileTint(for item: FloatingMetricItem) -> Color {
        switch item {
        case .cpu: return MetricTint.cpu(snapshot.cpu.totalUsage)
        case .memory: return MetricTint.memory(snapshot.memory.usageRatio)
        case .network: return palette.accentBlue
        case .thermal: return snapshot.thermalLevel.tintColor
        case .storage: return MetricTint.storage(snapshot.storage.usageRatio)
        case .uptime: return palette.accentCyan
        }
    }

    // MARK: - 2. Device & Uptime

    private var deviceContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(snapshot.device.marketingName)
                        .font(.title3.weight(.bold))
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    Text("\(snapshot.device.osName) \(snapshot.device.osVersion)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.accentBlue)
                        .lineLimit(1)
                }

                Text("\(snapshot.device.spec.chipName) · \(snapshot.device.spec.processNode)")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("device.uptime", fallback: "Uptime"))
                        .font(.caption2)
                        .foregroundStyle(palette.secondaryText)
                    Text(MetricFormatters.uptime(snapshot.device.uptime))
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("device.boot_time", fallback: "Last Boot"))
                        .font(.caption2)
                        .foregroundStyle(palette.secondaryText)
                    Text(MetricFormatters.bootDate(snapshot.device.bootDate))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    // MARK: - 3. Dedicated CPU Usage Module (Total + User/System + Per-Core Bars)

    private var cpuContent: some View {
        let cpu = snapshot.cpu
        let tint = MetricTint.cpu(cpu.totalUsage)
        let previewCores = Array(cpu.cores.prefix(6))

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(MetricFormatters.percent(cpu.totalUsage, decimals: 1))
                        .font(.title.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                    Text(cpu.topologyDescription)
                        .font(.caption2)
                        .foregroundStyle(palette.secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                VStack(alignment: .trailing, spacing: 3) {
                    Text("\(L10n.tr("cpu.user", fallback: "User")) \(MetricFormatters.percent(cpu.userUsage, decimals: 1))")
                        .foregroundStyle(palette.accentBlue)
                    Text("\(L10n.tr("cpu.system", fallback: "System")) \(MetricFormatters.percent(cpu.systemUsage, decimals: 1))")
                        .foregroundStyle(palette.accentOrange)
                }
                .font(.caption.weight(.semibold))
                .monospacedDigit()
            }
            .padding(10)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            if !previewCores.isEmpty {
                let coreCols = [
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10)
                ]
                LazyVGrid(columns: coreCols, spacing: 6) {
                    ForEach(previewCores) { core in
                        let coreColor = MetricTint.core(core.kind)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Text("#\(core.id) \(core.kind.shortLabel)")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(palette.secondaryText)
                                    .lineLimit(1)
                                Spacer(minLength: 2)
                                Text(MetricFormatters.percent(core.totalUsage, decimals: 1))
                                    .font(.caption2.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.primaryText)
                            }
                            ProgressView(value: core.totalUsage)
                                .tint(coreColor)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                ProgressView(value: cpu.totalUsage)
                    .tint(tint)
                    .padding(10)
                    .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    // MARK: - 4. Dedicated Memory Module (Usage % + Used/Available + Breakdown)

    private var memoryContent: some View {
        let mem = snapshot.memory
        let tint = MetricTint.memory(mem.usageRatio)

        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(MetricFormatters.percent(mem.usageRatio, decimals: 1))
                        .font(.title.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                    Spacer()
                    Text("\(MetricFormatters.memory(mem.usedBytes)) / \(MetricFormatters.memory(mem.totalBytes))")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryText)
                }

                ProgressView(value: mem.usageRatio)
                    .tint(tint)
            }
            .padding(10)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            HStack(spacing: 8) {
                memoryStatPill(
                    title: L10n.tr("memory.active", fallback: "Active"),
                    value: MetricFormatters.memory(mem.activeBytes),
                    tint: palette.accentIndigo
                )
                memoryStatPill(
                    title: L10n.tr("memory.wired", fallback: "Wired"),
                    value: MetricFormatters.memory(mem.wiredBytes),
                    tint: palette.accentOrange
                )
                memoryStatPill(
                    title: L10n.tr("common.available", fallback: "Available"),
                    value: MetricFormatters.memory(mem.availableBytes),
                    tint: palette.accentTeal
                )
            }
        }
    }

    private func memoryStatPill(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(tint)
                .lineLimit(1)
            Text(value)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: - 5. Storage

    private var storageContent: some View {
        let storage = snapshot.storage
        let tint = MetricTint.storage(storage.usageRatio)

        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(MetricFormatters.percent(storage.usageRatio, decimals: 1))
                        .font(.title.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                    Spacer()
                    Text("\(L10n.tr("common.total", fallback: "Total")): \(MetricFormatters.storage(storage.totalBytes))")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryText)
                }

                ProgressView(value: storage.usageRatio)
                    .tint(tint)
            }
            .padding(10)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            HStack(spacing: 8) {
                memoryStatPill(
                    title: L10n.tr("common.used", fallback: "Used"),
                    value: MetricFormatters.storage(storage.usedBytes),
                    tint: tint
                )
                memoryStatPill(
                    title: L10n.tr("common.available", fallback: "Available"),
                    value: MetricFormatters.storage(storage.availableImportantBytes),
                    tint: palette.accentGreen
                )
                memoryStatPill(
                    title: L10n.tr("storage.purgeable", fallback: "Purgeable"),
                    value: MetricFormatters.storage(storage.purgeableBytes),
                    tint: palette.secondaryText
                )
            }
        }
    }

    // MARK: - 6. Thermal State

    private var thermalContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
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
                        .foregroundStyle(palette.secondaryText)
                }

                ProgressView(value: Double(snapshot.thermalLevel.rawValue + 1), total: 4.0)
                    .tint(snapshot.thermalLevel.tintColor)
            }
            .padding(10)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            Text(snapshot.thermalLevel.explanation)
                .font(.caption)
                .foregroundStyle(palette.secondaryText)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    // MARK: - 7. Network Speed

    private var networkContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(L10n.tr("network.download", fallback: "Download"), systemImage: "arrow.down.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.accentBlue)
                    Text(MetricFormatters.speed(snapshot.network.downloadBytesPerSec, unit: snapshot.speedUnit))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Label(L10n.tr("network.upload", fallback: "Upload"), systemImage: "arrow.up.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.accentGreen)
                    Text(MetricFormatters.speed(snapshot.network.uploadBytesPerSec, unit: snapshot.speedUnit))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack {
                Label(snapshot.network.interfaceType.title, systemImage: snapshot.network.interfaceType.symbolName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.accentBlue)
                Spacer()
                Text("↓ \(MetricFormatters.dataVolume(snapshot.network.todayDownloadBytes))  ↑ \(MetricFormatters.dataVolume(snapshot.network.todayUploadBytes))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(palette.secondaryText)
            }
            .padding(10)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}

// MARK: - Hidden UIWindow Host View for AVSampleBufferDisplayLayer + Trait Observation

struct PiPSampleBufferHostView: UIViewRepresentable {
    let displayLayer: AVSampleBufferDisplayLayer
    let onAttachedToWindow: () -> Void
    let onInterfaceStyleChanged: (UIUserInterfaceStyle) -> Void

    func makeUIView(context: Context) -> HostContainerView {
        HostContainerView(
            displayLayer: displayLayer,
            onAttachedToWindow: onAttachedToWindow,
            onInterfaceStyleChanged: onInterfaceStyleChanged
        )
    }

    func updateUIView(_ uiView: HostContainerView, context: Context) {
        uiView.onAttachedToWindow = onAttachedToWindow
        uiView.onInterfaceStyleChanged = onInterfaceStyleChanged
    }

    final class HostContainerView: UIView {
        private let displayLayer: AVSampleBufferDisplayLayer
        var onAttachedToWindow: () -> Void
        var onInterfaceStyleChanged: (UIUserInterfaceStyle) -> Void
        private var didNotifyAttach = false

        init(
            displayLayer: AVSampleBufferDisplayLayer,
            onAttachedToWindow: @escaping () -> Void,
            onInterfaceStyleChanged: @escaping (UIUserInterfaceStyle) -> Void
        ) {
            self.displayLayer = displayLayer
            self.onAttachedToWindow = onAttachedToWindow
            self.onInterfaceStyleChanged = onInterfaceStyleChanged
            super.init(frame: CGRect(x: 0, y: 0, width: 16, height: 9))
            backgroundColor = .clear
            isUserInteractionEnabled = false
            displayLayer.videoGravity = .resizeAspect
            displayLayer.preventsDisplaySleepDuringVideoPlayback = false
            layer.addSublayer(displayLayer)

            registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: HostContainerView, _) in
                self.onInterfaceStyleChanged(self.traitCollection.userInterfaceStyle)
            }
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
            if window != nil {
                onInterfaceStyleChanged(traitCollection.userInterfaceStyle)
                if !didNotifyAttach {
                    didNotifyAttach = true
                    onAttachedToWindow()
                }
            }
        }
    }
}
