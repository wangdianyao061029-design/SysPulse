import SwiftUI
import AVFoundation
import UIKit

// MARK: - Immutable Snapshot for Floating Overlay Rendering

struct FloatingOverlaySnapshot {
    /// Unified 5:4 canvas size shared by Global Monitor and all 6 single-module floating windows.
    static let unifiedCanvasSize = CGSize(width: 380, height: 304)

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

    var progressTrack: Color {
        scheme == .dark
            ? resolve(.tertiarySystemFill)
            : resolve(.systemGray5)
    }

    var primaryText: Color { resolve(.label) }
    var secondaryText: Color { resolve(.secondaryLabel) }
    var tertiaryText: Color { resolve(.tertiaryLabel) }

    var accentPurple: Color { resolve(.systemPurple) }
    var accentBlue: Color { resolve(.systemBlue) }
    var accentIndigo: Color { resolve(.systemIndigo) }
    var accentOrange: Color { resolve(.systemOrange) }
    var accentCyan: Color { resolve(.systemCyan) }
    var accentGray: Color { resolve(.systemGray) }
    var accentGreen: Color { resolve(.systemGreen) }
    var accentYellow: Color { resolve(.systemYellow) }
    var accentRed: Color { resolve(.systemRed) }

    func thermalColor(for level: ThermalLevel) -> Color {
        switch level {
        case .nominal: return accentGreen
        case .fair: return accentYellow
        case .serious: return accentOrange
        case .critical: return accentRed
        }
    }
}

// MARK: - Solid Flat Horizontal Progress Bar (Light-Gray Track, Pure Solid Fill, No Gradient)

private struct SolidProgressBar: View {
    let progress: Double
    let fillColor: Color
    let trackColor: Color
    var height: CGFloat = 6

    private var clamped: Double {
        min(max(progress, 0), 1)
    }

    var body: some View {
        GeometryReader { proxy in
            let totalWidth = max(proxy.size.width, 0)
            let fillWidth = clamped > 0 ? max(totalWidth * clamped, height * 0.6) : 0

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(trackColor)
                if fillWidth > 0 {
                    Capsule(style: .continuous)
                        .fill(fillColor)
                        .frame(width: min(fillWidth, totalWidth))
                }
            }
        }
        .frame(height: height)
    }
}

// MARK: - SwiftUI Canvas Rendered into PiP Frames (Unified 380x304, Light/Dark Adaptive)

struct FloatingOverlayCardView: View {
    let snapshot: FloatingOverlaySnapshot

    private var palette: AdaptiveOverlayPalette {
        AdaptiveOverlayPalette(scheme: snapshot.colorScheme)
    }

    var body: some View {
        let size = snapshot.canvasSize

        Group {
            switch snapshot.mode {
            case .global:
                globalMonitorCard
            case .device:
                moduleWrapper { deviceContent }
            case .cpu:
                moduleWrapper { cpuContent }
            case .memory:
                moduleWrapper { memoryContent }
            case .storage:
                moduleWrapper { storageContent }
            case .thermal:
                moduleWrapper { thermalContent }
            case .network:
                moduleWrapper { networkContent }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(palette.canvasBackground)
        .foregroundStyle(palette.primaryText)
        .environment(\.colorScheme, snapshot.colorScheme)
        .environment(\.locale, snapshot.appLanguage.locale)
    }

    // MARK: - 1. Global Monitor Card (Exact Requested Layout + Customizable Metrics)

    private var globalMonitorCard: some View {
        let selected = Set(snapshot.selectedGlobalMetrics)
        let showCPU = selected.contains(.cpu)
        let showMemory = selected.contains(.memory)
        let showNetwork = selected.contains(.network)
        let showThermal = selected.contains(.thermal)
        let showStorage = selected.contains(.storage)
        let showUptime = selected.contains(.uptime)
        let hasExtraStrip = showStorage || showUptime

        return VStack(alignment: .leading, spacing: hasExtraStrip ? 6 : 8) {
            // Top Header: Left = 全局监控（实时） | Right = Thermometer + Thermal Status + Timestamp
            HStack(spacing: 6) {
                Text(L10n.tr("floating.global_card.title", fallback: "Global Monitor (Live)"))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)

                Spacer(minLength: 6)

                if showThermal {
                    HStack(spacing: 3) {
                        Image(systemName: snapshot.thermalLevel.symbolName)
                            .font(.system(size: 11, weight: .semibold))
                        Text(snapshot.thermalLevel.title)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(palette.thermalColor(for: snapshot.thermalLevel))
                    .lineLimit(1)
                }

                Text(MetricFormatters.timeOfDay(snapshot.timestamp))
                    .font(.system(size: 10.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.tertiaryText)
                    .lineLimit(1)
            }

            // Upper Section: CPU 6-Core List (核#1~核#4 blue, 核#5~核#6 indigo, solid fill, light gray track)
            if showCPU {
                cpuSixCorePanel(compact: hasExtraStrip)
            }

            // Lower Section: Left = 5 Memory Categories | Right = Network (Session Total + Live Speed)
            if showMemory || showNetwork {
                HStack(alignment: .top, spacing: 8) {
                    if showMemory {
                        memoryFiveRowPanel(compact: hasExtraStrip)
                            .frame(maxWidth: .infinity)
                    }
                    if showNetwork {
                        networkDualBlockPanel(compact: hasExtraStrip)
                            .frame(width: showMemory ? 132 : nil)
                            .frame(maxWidth: showMemory ? 132 : .infinity)
                    }
                }
            }

            // Optional Extra Strip if user also toggled Storage or Uptime in Displayed Metrics
            if hasExtraStrip {
                HStack(spacing: 8) {
                    if showStorage {
                        HStack(spacing: 4) {
                            Image(systemName: "internaldrive")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(palette.accentCyan)
                            Text("\(L10n.tr("floating.metric.storage_short", fallback: "Storage")) \(MetricFormatters.percent(snapshot.storage.usageRatio, decimals: 1)) · \(L10n.tr("common.available", fallback: "Avail")) \(MetricFormatters.storage(snapshot.storage.availableImportantBytes))")
                                .font(.system(size: 9.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(palette.secondaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if showUptime {
                        HStack(spacing: 4) {
                            Image(systemName: "clock")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(palette.accentBlue)
                            Text(MetricFormatters.uptime(snapshot.device.uptime))
                                .font(.system(size: 9.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(palette.secondaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: - CPU 6-Core List Panel (6 Rows: 核#1..核#6)

    private struct CoreRowData: Identifiable {
        let id: Int       // 1...6
        let usage: Double // 0...1
        let isPerformance: Bool
    }

    private func buildSixCoreRows() -> [CoreRowData] {
        let cores = snapshot.cpu.cores
        return (0..<6).map { index in
            if index < cores.count {
                let core = cores[index]
                let isP = core.kind == .performance || (core.kind == .standard && index >= 4)
                return CoreRowData(id: index + 1, usage: core.totalUsage, isPerformance: isP)
            } else {
                return CoreRowData(id: index + 1, usage: 0, isPerformance: index >= 4)
            }
        }
    }

    private func cpuSixCorePanel(compact: Bool) -> some View {
        let rows = buildSixCoreRows()
        let prefix = L10n.tr("floating.cpu.core_prefix", fallback: "Core #")
        let labelWidth: CGFloat = snapshot.appLanguage == .simplifiedChinese ? 34 : 46

        return VStack(alignment: .leading, spacing: compact ? 3.5 : 4.5) {
            ForEach(rows) { row in
                HStack(spacing: 6) {
                    Text("\(prefix)\(row.id)")
                        .font(.system(size: 10.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.primaryText)
                        .frame(width: labelWidth, alignment: .leading)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(MetricFormatters.percent(row.usage, decimals: 1))
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryText)
                        .frame(width: 40, alignment: .trailing)
                        .lineLimit(1)

                    SolidProgressBar(
                        progress: row.usage,
                        fillColor: row.isPerformance ? palette.accentIndigo : palette.accentBlue,
                        trackColor: palette.progressTrack,
                        height: compact ? 5.5 : 6.5
                    )
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, compact ? 7 : 8)
        .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: - Memory 5-Row Category Panel (Purple/Blue/Orange/Cyan/Gray)

    private struct MemoryCategoryRow: Identifiable {
        let id: String
        let label: String
        let bytes: UInt64
        let color: Color
    }

    private func memoryCategories() -> [MemoryCategoryRow] {
        let mem = snapshot.memory
        return [
            MemoryCategoryRow(
                id: "wired",
                label: L10n.tr("floating.memory.wired", fallback: "Wired"),
                bytes: mem.wiredBytes,
                color: palette.accentPurple
            ),
            MemoryCategoryRow(
                id: "active",
                label: L10n.tr("floating.memory.active", fallback: "Active"),
                bytes: mem.activeBytes,
                color: palette.accentBlue
            ),
            MemoryCategoryRow(
                id: "inactive",
                label: L10n.tr("floating.memory.inactive", fallback: "Inactive"),
                bytes: mem.inactiveBytes,
                color: palette.accentOrange
            ),
            MemoryCategoryRow(
                id: "compressed",
                label: L10n.tr("floating.memory.compressed", fallback: "Compressed"),
                bytes: mem.compressedBytes,
                color: palette.accentCyan
            ),
            MemoryCategoryRow(
                id: "free",
                label: L10n.tr("floating.memory.free", fallback: "Free"),
                bytes: mem.freeBytes,
                color: palette.accentGray
            )
        ]
    }

    private func memoryFiveRowPanel(compact: Bool) -> some View {
        let total = max(Double(snapshot.memory.totalBytes), 1)
        let rows = memoryCategories()
        let labelWidth: CGFloat = snapshot.appLanguage == .simplifiedChinese ? 36 : 46

        return VStack(alignment: .leading, spacing: compact ? 5 : 7) {
            ForEach(rows) { row in
                HStack(spacing: 5) {
                    Circle()
                        .fill(row.color)
                        .frame(width: 6.5, height: 6.5)

                    Text(row.label)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(palette.primaryText)
                        .frame(width: labelWidth, alignment: .leading)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    SolidProgressBar(
                        progress: Double(row.bytes) / total,
                        fillColor: row.color,
                        trackColor: palette.progressTrack,
                        height: compact ? 5.5 : 6.5
                    )

                    Text(MetricFormatters.memoryGB(row.bytes))
                        .font(.system(size: 10, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryText)
                        .frame(width: 48, alignment: .trailing)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, compact ? 7 : 9)
        .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: - Network Right-Hand Dual Blocks (本次累计 + 实时速率)

    private func networkDualBlockPanel(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 7) {
            // Block 1: 本次累计
            VStack(alignment: .leading, spacing: compact ? 3 : 4) {
                Text(L10n.tr("floating.network.session_total", fallback: "Session Total"))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)

                networkArrowLine(
                    symbol: "arrow.up",
                    tint: palette.accentGreen,
                    value: MetricFormatters.dataVolume(snapshot.network.sessionUploadBytes)
                )
                networkArrowLine(
                    symbol: "arrow.down",
                    tint: palette.accentBlue,
                    value: MetricFormatters.dataVolume(snapshot.network.sessionDownloadBytes)
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 9)
            .padding(.vertical, compact ? 5.5 : 7)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            // Block 2: 实时速率
            VStack(alignment: .leading, spacing: compact ? 3 : 4) {
                Text(L10n.tr("floating.network.realtime_speed", fallback: "Live Speed"))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)

                networkArrowLine(
                    symbol: "arrow.up",
                    tint: palette.accentGreen,
                    value: MetricFormatters.speed(snapshot.network.uploadBytesPerSec, unit: snapshot.speedUnit)
                )
                networkArrowLine(
                    symbol: "arrow.down",
                    tint: palette.accentBlue,
                    value: MetricFormatters.speed(snapshot.network.downloadBytesPerSec, unit: snapshot.speedUnit)
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 9)
            .padding(.vertical, compact ? 5.5 : 7)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private func networkArrowLine(symbol: String, tint: Color, value: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 10)
            Text(value)
                .font(.system(size: 11, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    // MARK: - Single-Module Standard Wrapper (Unified 380x304)

    @ViewBuilder
    private func moduleWrapper<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: snapshot.mode.symbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.accentBlue)
                Text(snapshot.mode.title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(MetricFormatters.timeOfDay(snapshot.timestamp))
                    .font(.system(size: 10.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.tertiaryText)
            }

            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    // MARK: - 2. Device & Uptime Single Module

    private var deviceContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(snapshot.device.marketingName)
                        .font(.title2.weight(.bold))
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    Text("\(snapshot.device.osName) \(snapshot.device.osVersion)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.accentBlue)
                }

                Text("\(snapshot.device.spec.chipName) · \(snapshot.device.spec.processNode)")
                    .font(.subheadline)
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)

                Text("\(snapshot.device.spec.cpuSummary) · \(snapshot.device.spec.gpuSummary)")
                    .font(.caption)
                    .foregroundStyle(palette.tertiaryText)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            HStack(spacing: 10) {
                statCard(
                    title: L10n.tr("device.uptime", fallback: "Uptime"),
                    value: MetricFormatters.uptime(snapshot.device.uptime),
                    tint: palette.accentBlue
                )
                statCard(
                    title: L10n.tr("device.boot_time", fallback: "Last Boot"),
                    value: MetricFormatters.bootDate(snapshot.device.bootDate),
                    tint: palette.secondaryText
                )
            }
        }
    }

    // MARK: - 3. Dedicated CPU Single Module

    private var cpuContent: some View {
        let cpu = snapshot.cpu
        let tint = MetricTint.cpu(cpu.totalUsage)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(MetricFormatters.percent(cpu.totalUsage, decimals: 1))
                        .font(.title.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                    Text(cpu.topologyDescription)
                        .font(.caption)
                        .foregroundStyle(palette.secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(L10n.tr("cpu.user", fallback: "User")) \(MetricFormatters.percent(cpu.userUsage, decimals: 1))")
                        .foregroundStyle(palette.accentBlue)
                    Text("\(L10n.tr("cpu.system", fallback: "System")) \(MetricFormatters.percent(cpu.systemUsage, decimals: 1))")
                        .foregroundStyle(palette.accentOrange)
                    Text("\(L10n.tr("cpu.idle", fallback: "Idle")) \(MetricFormatters.percent(cpu.idleUsage, decimals: 1))")
                        .foregroundStyle(palette.secondaryText)
                }
                .font(.caption.weight(.semibold))
                .monospacedDigit()
            }
            .padding(12)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            cpuSixCorePanel(compact: false)
        }
    }

    // MARK: - 4. Dedicated Memory Single Module

    private var memoryContent: some View {
        let mem = snapshot.memory
        let tint = MetricTint.memory(mem.usageRatio)

        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(MetricFormatters.percent(mem.usageRatio, decimals: 1))
                        .font(.title.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                    Spacer()
                    Text("\(MetricFormatters.memory(mem.usedBytes)) / \(MetricFormatters.memory(mem.totalBytes))")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryText)
                }

                SolidProgressBar(
                    progress: mem.usageRatio,
                    fillColor: tint,
                    trackColor: palette.progressTrack,
                    height: 8
                )
            }
            .padding(12)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            memoryFiveRowPanel(compact: false)
        }
    }

    // MARK: - 5. Dedicated Storage Single Module

    private var storageContent: some View {
        let storage = snapshot.storage
        let tint = MetricTint.storage(storage.usageRatio)

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(MetricFormatters.percent(storage.usageRatio, decimals: 1))
                        .font(.largeTitle.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                    Spacer()
                    Text("\(L10n.tr("common.total", fallback: "Total")): \(MetricFormatters.storage(storage.totalBytes))")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryText)
                }

                SolidProgressBar(
                    progress: storage.usageRatio,
                    fillColor: tint,
                    trackColor: palette.progressTrack,
                    height: 9
                )
            }
            .padding(14)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            HStack(spacing: 8) {
                statCard(
                    title: L10n.tr("common.used", fallback: "Used"),
                    value: MetricFormatters.storage(storage.usedBytes),
                    tint: tint
                )
                statCard(
                    title: L10n.tr("common.available", fallback: "Available"),
                    value: MetricFormatters.storage(storage.availableImportantBytes),
                    tint: palette.accentGreen
                )
                statCard(
                    title: L10n.tr("storage.purgeable", fallback: "Purgeable"),
                    value: MetricFormatters.storage(storage.purgeableBytes),
                    tint: palette.secondaryText
                )
            }
        }
    }

    // MARK: - 6. Dedicated Thermal State Single Module

    private var thermalContent: some View {
        let thermalColor = palette.thermalColor(for: snapshot.thermalLevel)

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: snapshot.thermalLevel.symbolName)
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(thermalColor)

                    Text(snapshot.thermalLevel.title)
                        .font(.title.weight(.bold))
                        .foregroundStyle(thermalColor)

                    Spacer()

                    Text("\(L10n.tr("floating.metric.cpu_short", fallback: "CPU")) \(MetricFormatters.percent(snapshot.cpu.totalUsage, decimals: 1))")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryText)
                }

                SolidProgressBar(
                    progress: Double(snapshot.thermalLevel.rawValue + 1) / 4.0,
                    fillColor: thermalColor,
                    trackColor: palette.progressTrack,
                    height: 9
                )
            }
            .padding(14)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            Text(snapshot.thermalLevel.explanation)
                .font(.subheadline)
                .foregroundStyle(palette.secondaryText)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    // MARK: - 7. Dedicated Network Single Module

    private var networkContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr("floating.network.realtime_speed", fallback: "Live Speed"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.secondaryText)
                    networkArrowLine(
                        symbol: "arrow.up",
                        tint: palette.accentGreen,
                        value: MetricFormatters.speed(snapshot.network.uploadBytesPerSec, unit: snapshot.speedUnit)
                    )
                    networkArrowLine(
                        symbol: "arrow.down",
                        tint: palette.accentBlue,
                        value: MetricFormatters.speed(snapshot.network.downloadBytesPerSec, unit: snapshot.speedUnit)
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr("floating.network.session_total", fallback: "Session Total"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.secondaryText)
                    networkArrowLine(
                        symbol: "arrow.up",
                        tint: palette.accentGreen,
                        value: MetricFormatters.dataVolume(snapshot.network.sessionUploadBytes)
                    )
                    networkArrowLine(
                        symbol: "arrow.down",
                        tint: palette.accentBlue,
                        value: MetricFormatters.dataVolume(snapshot.network.sessionDownloadBytes)
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack {
                Label(snapshot.network.interfaceType.title, systemImage: snapshot.network.interfaceType.symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.accentBlue)
                Spacer()
                Text("\(L10n.tr("network.today_traffic", fallback: "Today")): ↓ \(MetricFormatters.dataVolume(snapshot.network.todayDownloadBytes))  ↑ \(MetricFormatters.dataVolume(snapshot.network.todayUploadBytes))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(12)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private func statCard(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(tint)
                .lineLimit(1)
            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
            super.init(frame: CGRect(x: 0, y: 0, width: 38, height: 30))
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
            } else {
                didNotifyAttach = false
            }
        }
    }
}
