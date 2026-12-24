import SwiftUI
import AVFoundation
import UIKit

// MARK: - Immutable Snapshot for Floating Overlay Rendering

struct FloatingOverlaySnapshot {
    /// Unified 561×319 canvas size (exact 561:319 widescreen ratio; @2x = 1122×638 px)
    /// shared by Global Monitor and all 6 single-module floating windows.
    static let unifiedCanvasSize = CGSize(width: 561, height: 319)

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
    var height: CGFloat = 7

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

// MARK: - SwiftUI Canvas Rendered into PiP Frames (Unified 561×319, Light/Dark Adaptive)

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

    // MARK: - 1. Global Monitor Card (561×319 Widescreen Layout + Customizable Metrics)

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
            HStack(spacing: 8) {
                Text(L10n.tr("floating.global_card.title", fallback: "Global Monitor (Live)"))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)

                Spacer(minLength: 8)

                if showThermal {
                    HStack(spacing: 4) {
                        Image(systemName: snapshot.thermalLevel.symbolName)
                            .font(.system(size: 13.5, weight: .semibold))
                        Text(snapshot.thermalLevel.title)
                            .font(.system(size: 13.5, weight: .semibold))
                    }
                    .foregroundStyle(palette.thermalColor(for: snapshot.thermalLevel))
                    .lineLimit(1)
                }

                Text(MetricFormatters.timeOfDay(snapshot.timestamp))
                    .font(.system(size: 12.5, weight: .medium))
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
                HStack(alignment: .top, spacing: 10) {
                    if showMemory {
                        memoryFiveRowPanel(compact: hasExtraStrip)
                            .frame(maxWidth: .infinity)
                    }
                    if showNetwork {
                        networkDualBlockPanel(compact: hasExtraStrip)
                            .frame(width: showMemory ? 196 : nil)
                            .frame(maxWidth: showMemory ? 196 : .infinity)
                    }
                }
            }

            // Optional Extra Strip if user also toggled Storage or Uptime in Displayed Metrics
            if hasExtraStrip {
                HStack(spacing: 12) {
                    if showStorage {
                        HStack(spacing: 5) {
                            Image(systemName: "internaldrive")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(palette.accentCyan)
                            Text("\(L10n.tr("floating.metric.storage_short", fallback: "Storage")) \(MetricFormatters.percent(snapshot.storage.usageRatio, decimals: 1)) · \(L10n.tr("common.available", fallback: "Avail")) \(MetricFormatters.storage(snapshot.storage.availableImportantBytes))")
                                .font(.system(size: 11.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(palette.secondaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if showUptime {
                        HStack(spacing: 5) {
                            Image(systemName: "clock")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(palette.accentBlue)
                            Text(MetricFormatters.uptime(snapshot.device.uptime))
                                .font(.system(size: 11.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(palette.secondaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5.5)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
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

    private func cpuSixCorePanel(compact: Bool, expanded: Bool = false) -> some View {
        let rows = buildSixCoreRows()
        let prefix = L10n.tr("floating.cpu.core_prefix", fallback: "Core #")
        let fontSize: CGFloat = expanded ? 14 : (compact ? 11.5 : 12.5)
        let labelWidth: CGFloat = snapshot.appLanguage == .simplifiedChinese ? (expanded ? 48 : 42) : (expanded ? 64 : 56)
        let percentWidth: CGFloat = expanded ? 54 : 48

        return VStack(alignment: .leading, spacing: expanded ? 14 : (compact ? 3.5 : 4.5)) {
            ForEach(rows) { row in
                HStack(spacing: 8) {
                    Text("\(prefix)\(row.id)")
                        .font(.system(size: fontSize, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.primaryText)
                        .frame(width: labelWidth, alignment: .leading)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(MetricFormatters.percent(row.usage, decimals: 1))
                        .font(.system(size: fontSize, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryText)
                        .frame(width: percentWidth, alignment: .trailing)
                        .lineLimit(1)

                    SolidProgressBar(
                        progress: row.usage,
                        fillColor: row.isPerformance ? palette.accentIndigo : palette.accentBlue,
                        trackColor: palette.progressTrack,
                        height: expanded ? 9.5 : (compact ? 6.5 : 8)
                    )
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, expanded ? 14 : (compact ? 6 : 8))
        .frame(maxWidth: .infinity, maxHeight: expanded ? .infinity : nil, alignment: .center)
        .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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

    private func memoryFiveRowPanel(compact: Bool, expanded: Bool = false) -> some View {
        let total = max(Double(snapshot.memory.totalBytes), 1)
        let rows = memoryCategories()
        let fontSize: CGFloat = expanded ? 14 : (compact ? 11.5 : 12.5)
        let valueSize: CGFloat = expanded ? 13.5 : (compact ? 11 : 12)
        let labelWidth: CGFloat = snapshot.appLanguage == .simplifiedChinese ? (expanded ? 48 : 44) : (expanded ? 80 : 68)
        let valueWidth: CGFloat = expanded ? 66 : 58

        return VStack(alignment: .leading, spacing: expanded ? 16 : (compact ? 4.5 : 6.5)) {
            ForEach(rows) { row in
                HStack(spacing: 7) {
                    Circle()
                        .fill(row.color)
                        .frame(width: expanded ? 9 : (compact ? 7 : 8), height: expanded ? 9 : (compact ? 7 : 8))

                    Text(row.label)
                        .font(.system(size: fontSize, weight: .medium))
                        .foregroundStyle(palette.primaryText)
                        .frame(width: labelWidth, alignment: .leading)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    SolidProgressBar(
                        progress: Double(row.bytes) / total,
                        fillColor: row.color,
                        trackColor: palette.progressTrack,
                        height: expanded ? 9.5 : (compact ? 6.5 : 8)
                    )

                    Text(MetricFormatters.memoryGB(row.bytes))
                        .font(.system(size: valueSize, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryText)
                        .frame(width: valueWidth, alignment: .trailing)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, expanded ? 14 : (compact ? 6.5 : 8.5))
        .frame(maxWidth: .infinity, maxHeight: expanded ? .infinity : nil, alignment: .center)
        .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Network Right-Hand Dual Blocks (本次累计 + 实时速率)

    private func networkDualBlockPanel(compact: Bool) -> some View {
        let titleSize: CGFloat = compact ? 10.5 : 11.5
        let valueSize: CGFloat = compact ? 12 : 13.5
        let arrowSize: CGFloat = compact ? 10.5 : 11.5

        return VStack(alignment: .leading, spacing: compact ? 5 : 7) {
            // Block 1: 本次累计
            VStack(alignment: .leading, spacing: compact ? 2.5 : 4) {
                Text(L10n.tr("floating.network.session_total", fallback: "Session Total"))
                    .font(.system(size: titleSize, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)

                networkArrowLine(
                    symbol: "arrow.up",
                    tint: palette.accentGreen,
                    value: MetricFormatters.dataVolume(snapshot.network.sessionUploadBytes),
                    arrowSize: arrowSize,
                    valueSize: valueSize
                )
                networkArrowLine(
                    symbol: "arrow.down",
                    tint: palette.accentBlue,
                    value: MetricFormatters.dataVolume(snapshot.network.sessionDownloadBytes),
                    arrowSize: arrowSize,
                    valueSize: valueSize
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, compact ? 5.5 : 7.5)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            // Block 2: 实时速率
            VStack(alignment: .leading, spacing: compact ? 2.5 : 4) {
                Text(L10n.tr("floating.network.realtime_speed", fallback: "Live Speed"))
                    .font(.system(size: titleSize, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)

                networkArrowLine(
                    symbol: "arrow.up",
                    tint: palette.accentGreen,
                    value: MetricFormatters.speed(snapshot.network.uploadBytesPerSec, unit: snapshot.speedUnit),
                    arrowSize: arrowSize,
                    valueSize: valueSize
                )
                networkArrowLine(
                    symbol: "arrow.down",
                    tint: palette.accentBlue,
                    value: MetricFormatters.speed(snapshot.network.downloadBytesPerSec, unit: snapshot.speedUnit),
                    arrowSize: arrowSize,
                    valueSize: valueSize
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, compact ? 5.5 : 7.5)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func networkArrowLine(
        symbol: String,
        tint: Color,
        value: String,
        arrowSize: CGFloat = 11.5,
        valueSize: CGFloat = 13.5
    ) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: arrowSize, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: arrowSize + 2)
            Text(value)
                .font(.system(size: valueSize, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    // MARK: - Single-Module Standard Wrapper (Unified 561×319)

    @ViewBuilder
    private func moduleWrapper<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: snapshot.mode.symbolName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(palette.accentBlue)
                Text(snapshot.mode.title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(MetricFormatters.timeOfDay(snapshot.timestamp))
                    .font(.system(size: 13, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.tertiaryText)
            }

            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    // MARK: - 2. Device & Uptime Single Module (561×319)

    private var deviceContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(snapshot.device.marketingName)
                        .font(.system(size: 26, weight: .bold))
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text("\(snapshot.device.osName) \(snapshot.device.osVersion)")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.accentBlue)
                }

                Text("\(snapshot.device.spec.chipName) · \(snapshot.device.spec.processNode)")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)

                Text("\(snapshot.device.spec.cpuSummary) · \(snapshot.device.spec.gpuSummary)")
                    .font(.system(size: 14))
                    .foregroundStyle(palette.tertiaryText)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 12) {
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

    // MARK: - 3. Dedicated CPU Single Module (561×319 Widescreen Split)

    private var cpuContent: some View {
        let cpu = snapshot.cpu
        let tint = MetricTint.cpu(cpu.totalUsage)

        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text(MetricFormatters.percent(cpu.totalUsage, decimals: 1))
                    .font(.system(size: 36, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(cpu.topologyDescription)
                    .font(.system(size: 13))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(2)

                Spacer(minLength: 6)

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(L10n.tr("cpu.user", fallback: "User"))  \(MetricFormatters.percent(cpu.userUsage, decimals: 1))")
                        .foregroundStyle(palette.accentBlue)
                    Text("\(L10n.tr("cpu.system", fallback: "System"))  \(MetricFormatters.percent(cpu.systemUsage, decimals: 1))")
                        .foregroundStyle(palette.accentOrange)
                    Text("\(L10n.tr("cpu.idle", fallback: "Idle"))  \(MetricFormatters.percent(cpu.idleUsage, decimals: 1))")
                        .foregroundStyle(palette.secondaryText)
                }
                .font(.system(size: 13.5, weight: .semibold))
                .monospacedDigit()
            }
            .padding(14)
            .frame(minWidth: 186, maxWidth: 186, maxHeight: .infinity, alignment: .topLeading)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            cpuSixCorePanel(compact: false, expanded: true)
        }
    }

    // MARK: - 4. Dedicated Memory Single Module (561×319 Widescreen Split)

    private var memoryContent: some View {
        let mem = snapshot.memory
        let tint = MetricTint.memory(mem.usageRatio)

        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text(MetricFormatters.percent(mem.usageRatio, decimals: 1))
                    .font(.system(size: 36, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                SolidProgressBar(
                    progress: mem.usageRatio,
                    fillColor: tint,
                    trackColor: palette.progressTrack,
                    height: 10
                )

                Text("\(MetricFormatters.memory(mem.usedBytes)) / \(MetricFormatters.memory(mem.totalBytes))")
                    .font(.system(size: 14, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 4)

                Text("\(L10n.tr("common.available", fallback: "Available")): \(MetricFormatters.memory(mem.availableBytes))")
                    .font(.system(size: 13, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
            }
            .padding(14)
            .frame(minWidth: 186, maxWidth: 186, maxHeight: .infinity, alignment: .topLeading)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            memoryFiveRowPanel(compact: false, expanded: true)
        }
    }

    // MARK: - 5. Dedicated Storage Single Module (561×319)

    private var storageContent: some View {
        let storage = snapshot.storage
        let tint = MetricTint.storage(storage.usageRatio)

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(MetricFormatters.percent(storage.usageRatio, decimals: 1))
                        .font(.system(size: 38, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                    Spacer()
                    Text("\(L10n.tr("common.total", fallback: "Total")): \(MetricFormatters.storage(storage.totalBytes))")
                        .font(.system(size: 17, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryText)
                }

                SolidProgressBar(
                    progress: storage.usageRatio,
                    fillColor: tint,
                    trackColor: palette.progressTrack,
                    height: 11
                )
            }
            .padding(16)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 12) {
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

    // MARK: - 6. Dedicated Thermal State Single Module (561×319)

    private var thermalContent: some View {
        let thermalColor = palette.thermalColor(for: snapshot.thermalLevel)

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: snapshot.thermalLevel.symbolName)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(thermalColor)

                    Text(snapshot.thermalLevel.title)
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(thermalColor)

                    Spacer()

                    Text("\(L10n.tr("floating.metric.cpu_short", fallback: "CPU")) \(MetricFormatters.percent(snapshot.cpu.totalUsage, decimals: 1))")
                        .font(.system(size: 17, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryText)
                }

                SolidProgressBar(
                    progress: Double(snapshot.thermalLevel.rawValue + 1) / 4.0,
                    fillColor: thermalColor,
                    trackColor: palette.progressTrack,
                    height: 11
                )
            }
            .padding(16)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text(snapshot.thermalLevel.explanation)
                .font(.system(size: 16))
                .foregroundStyle(palette.secondaryText)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: - 7. Dedicated Network Single Module (561×319)

    private var networkContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.tr("floating.network.realtime_speed", fallback: "Live Speed"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)
                    networkArrowLine(
                        symbol: "arrow.up",
                        tint: palette.accentGreen,
                        value: MetricFormatters.speed(snapshot.network.uploadBytesPerSec, unit: snapshot.speedUnit),
                        arrowSize: 16,
                        valueSize: 22
                    )
                    networkArrowLine(
                        symbol: "arrow.down",
                        tint: palette.accentBlue,
                        value: MetricFormatters.speed(snapshot.network.downloadBytesPerSec, unit: snapshot.speedUnit),
                        arrowSize: 16,
                        valueSize: 22
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.tr("floating.network.session_total", fallback: "Session Total"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)
                    networkArrowLine(
                        symbol: "arrow.up",
                        tint: palette.accentGreen,
                        value: MetricFormatters.dataVolume(snapshot.network.sessionUploadBytes),
                        arrowSize: 16,
                        valueSize: 22
                    )
                    networkArrowLine(
                        symbol: "arrow.down",
                        tint: palette.accentBlue,
                        value: MetricFormatters.dataVolume(snapshot.network.sessionDownloadBytes),
                        arrowSize: 16,
                        valueSize: 22
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            HStack {
                Label(snapshot.network.interfaceType.title, systemImage: snapshot.network.interfaceType.symbolName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.accentBlue)
                Spacer()
                Text("\(L10n.tr("network.today_traffic", fallback: "Today")): ↓ \(MetricFormatters.dataVolume(snapshot.network.todayDownloadBytes))  ↑ \(MetricFormatters.dataVolume(snapshot.network.todayUploadBytes))")
                    .font(.system(size: 15))
                    .monospacedDigit()
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(15)
            .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func statCard(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 18, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(palette.tileBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
            super.init(frame: CGRect(x: 0, y: 0, width: 56, height: 32))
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
