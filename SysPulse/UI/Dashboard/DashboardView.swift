import SwiftUI
import Charts

enum DashboardDestination: Hashable {
    case cpu
    case memory
    case storage
    case thermal
    case network
    case device
}

struct DashboardView: View {
    let engine: SystemTelemetryEngine
    @State private var showQuickSettings = false

    private let twoColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        let _ = engine.appLanguage

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // 1. Device, OS Version, Chip & Uptime Banner
                    NavigationLink(value: DashboardDestination.device) {
                        DeviceSummaryCard(device: engine.device)
                    }
                    .buttonStyle(.plain)

                    // 2. Performance Section (CPU + Memory side-by-side)
                    DashboardSectionHeader(title: L10n.tr("dashboard.section.performance", fallback: "Performance"))

                    LazyVGrid(columns: twoColumns, spacing: 12) {
                        NavigationLink(value: DashboardDestination.cpu) {
                            CPUSummaryCard(cpu: engine.cpu)
                        }
                        .buttonStyle(.plain)

                        NavigationLink(value: DashboardDestination.memory) {
                            MemorySummaryCard(memory: engine.memory)
                        }
                        .buttonStyle(.plain)
                    }

                    // 3. Storage & Thermal Section
                    DashboardSectionHeader(title: L10n.tr("dashboard.section.system", fallback: "Storage & Thermal"))

                    NavigationLink(value: DashboardDestination.storage) {
                        StorageSummaryCard(storage: engine.storage)
                    }
                    .buttonStyle(.plain)

                    NavigationLink(value: DashboardDestination.thermal) {
                        ThermalSummaryCard(level: engine.thermalLevel)
                    }
                    .buttonStyle(.plain)

                    // 4. Network Speed Section
                    DashboardSectionHeader(title: L10n.tr("dashboard.section.connectivity", fallback: "Network & Device"))

                    NavigationLink(value: DashboardDestination.network) {
                        NetworkSummaryCard(
                            network: engine.network,
                            history: engine.networkHistory,
                            speedUnit: engine.speedUnit
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L10n.tr("dashboard.title", fallback: "System Status"))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        engine.togglePause()
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(engine.isRunning ? Color.green : Color.orange)
                                .frame(width: 8, height: 8)
                            Text(
                                engine.isRunning
                                    ? L10n.tr("dashboard.live", fallback: "Live")
                                    : L10n.tr("dashboard.paused", fallback: "Paused")
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(.secondarySystemGroupedBackground), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showQuickSettings.toggle()
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.body.weight(.medium))
                    }
                    .accessibilityLabel(L10n.tr("quick_settings.title", fallback: "Quick Settings"))
                    .popover(isPresented: $showQuickSettings, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
                        QuickSettingsPopoverView(engine: engine)
                            .presentationCompactAdaptation(.popover)
                    }
                }
            }
            .navigationDestination(for: DashboardDestination.self) { destination in
                switch destination {
                case .cpu:
                    CPUDetailView(engine: engine)
                case .memory:
                    MemoryDetailView(engine: engine)
                case .storage:
                    StorageDetailView(engine: engine)
                case .thermal:
                    ThermalDetailView(engine: engine)
                case .network:
                    NetworkDetailView(engine: engine)
                case .device:
                    DeviceDetailView(engine: engine)
                }
            }
        }
    }
}

// MARK: - Summary Cards

private struct DeviceSummaryCard: View {
    let device: DeviceInfo

    var body: some View {
        AppleCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: device.identifier.hasPrefix("iPad") ? "ipad" : "iphone")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.blue)
                        .frame(width: 44, height: 44)
                        .background(Color.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(device.marketingName)
                            .font(.headline)
                            .foregroundStyle(.primary)

                        Text("\(device.spec.chipName) · \(device.osName) \(device.osVersion)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 4)
                }

                Divider()

                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("device.uptime", fallback: "Uptime"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(MetricFormatters.uptime(device.uptime))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(L10n.tr("device.process_node", fallback: "Process Node"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(device.spec.processNode)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                    }
                }
            }
        }
    }
}

private struct CPUSummaryCard: View {
    let cpu: CPUMetrics

    var body: some View {
        let tint = MetricTint.cpu(cpu.totalUsage)
        AppleCard {
            VStack(alignment: .leading, spacing: 12) {
                CardHeaderView(
                    icon: "cpu",
                    iconColor: tint,
                    title: L10n.tr("cpu.title", fallback: "CPU")
                )

                HStack {
                    Spacer()
                    CircularRingGauge(
                        progress: cpu.totalUsage,
                        tint: tint,
                        lineWidth: 9,
                        size: 84,
                        centerText: MetricFormatters.percent(cpu.totalUsage, decimals: 0)
                    )
                    Spacer()
                }
                .padding(.vertical, 2)

                // Compact live per-core bar preview
                if !cpu.cores.isEmpty {
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(cpu.cores) { core in
                            GeometryReader { geo in
                                ZStack(alignment: .bottom) {
                                    Capsule()
                                        .fill(Color(.tertiarySystemFill))
                                    Capsule()
                                        .fill(MetricTint.core(core.kind))
                                        .frame(height: max(3, geo.size.height * CGFloat(core.totalUsage)))
                                }
                            }
                            .frame(height: 18)
                        }
                    }
                    .animation(.easeInOut(duration: 0.3), value: cpu.cores)
                }

                Text(cpu.topologyDescription)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }
}

private struct MemorySummaryCard: View {
    let memory: MemoryMetrics

    var body: some View {
        let tint = MetricTint.memory(memory.usageRatio)
        AppleCard {
            VStack(alignment: .leading, spacing: 12) {
                CardHeaderView(
                    icon: "memorychip",
                    iconColor: tint,
                    title: L10n.tr("memory.title", fallback: "Memory")
                )

                HStack {
                    Spacer()
                    CircularRingGauge(
                        progress: memory.usageRatio,
                        tint: tint,
                        lineWidth: 9,
                        size: 84,
                        centerText: MetricFormatters.percent(memory.usageRatio, decimals: 0)
                    )
                    Spacer()
                }
                .padding(.vertical, 2)

                SegmentedCapacityBar(
                    segments: [
                        CapacitySegment(id: "active", value: Double(memory.activeBytes), color: .indigo),
                        CapacitySegment(id: "wired", value: Double(memory.wiredBytes), color: .orange),
                        CapacitySegment(id: "compressed", value: Double(memory.compressedBytes), color: .pink)
                    ],
                    total: Double(max(memory.totalBytes, 1)),
                    height: 8
                )
                .padding(.vertical, 5)

                Text("\(MetricFormatters.memory(memory.usedBytes)) / \(MetricFormatters.memory(memory.totalBytes))")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }
}

private struct StorageSummaryCard: View {
    let storage: StorageMetrics

    var body: some View {
        let tint = MetricTint.storage(storage.usageRatio)
        AppleCard {
            VStack(alignment: .leading, spacing: 10) {
                CardHeaderView(
                    icon: "internaldrive",
                    iconColor: tint,
                    title: L10n.tr("storage.title", fallback: "Storage"),
                    trailingText: MetricFormatters.percent(storage.usageRatio, decimals: 1)
                )

                SegmentedCapacityBar(
                    segments: [
                        CapacitySegment(id: "used", value: Double(storage.usedBytes), color: tint),
                        CapacitySegment(id: "purgeable", value: Double(storage.purgeableBytes), color: .gray.opacity(0.45))
                    ],
                    total: Double(max(storage.totalBytes, 1)),
                    height: 12
                )

                HStack {
                    Text("\(L10n.tr("common.used", fallback: "Used")): \(MetricFormatters.storage(storage.usedBytes))")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)

                    Spacer()

                    Text("\(L10n.tr("common.available", fallback: "Available")): \(MetricFormatters.storage(storage.availableImportantBytes))")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                }
            }
        }
    }
}

private struct ThermalSummaryCard: View {
    let level: ThermalLevel

    var body: some View {
        AppleCard {
            VStack(alignment: .leading, spacing: 10) {
                CardHeaderView(
                    icon: level.symbolName,
                    iconColor: level.tintColor,
                    title: L10n.tr("thermal.title", fallback: "Thermal State"),
                    trailingText: level.title
                )

                // 4-step segmented thermal bar
                HStack(spacing: 6) {
                    ForEach(ThermalLevel.allCases) { step in
                        let isActive = step.rawValue <= level.rawValue
                        Capsule(style: .continuous)
                            .fill(isActive ? level.tintColor : Color(.tertiarySystemFill))
                            .frame(height: 8)
                    }
                }
                .animation(.easeInOut(duration: 0.3), value: level)

                Text(level.explanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }
}

private struct NetworkSummaryCard: View {
    let network: NetworkMetrics
    let history: [NetworkSamplePoint]
    let speedUnit: SpeedUnitPreference

    var body: some View {
        AppleCard {
            VStack(alignment: .leading, spacing: 12) {
                CardHeaderView(
                    icon: network.interfaceType.symbolName,
                    iconColor: network.interfaceType == .offline ? .gray : .green,
                    title: L10n.tr("network.title", fallback: "Network Speed"),
                    trailingText: network.interfaceType.title
                )

                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Label(L10n.tr("network.download", fallback: "Download"), systemImage: "arrow.down.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.blue)
                        Text(MetricFormatters.speed(network.downloadBytesPerSec, unit: speedUnit))
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 2) {
                        Label(L10n.tr("network.upload", fallback: "Upload"), systemImage: "arrow.up.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                        Text(MetricFormatters.speed(network.uploadBytesPerSec, unit: speedUnit))
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if history.count >= 2 {
                    Chart {
                        ForEach(history) { sample in
                            AreaMark(
                                x: .value("Time", sample.timestamp),
                                y: .value("Download", sample.downloadBytesPerSec)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.blue.opacity(0.24), Color.blue.opacity(0.02)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .interpolationMethod(.monotone)

                            LineMark(
                                x: .value("Time", sample.timestamp),
                                y: .value("Download", sample.downloadBytesPerSec),
                                series: .value("Dir", "Down")
                            )
                            .foregroundStyle(Color.blue)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                            .interpolationMethod(.monotone)

                            LineMark(
                                x: .value("Time", sample.timestamp),
                                y: .value("Upload", sample.uploadBytesPerSec),
                                series: .value("Dir", "Up")
                            )
                            .foregroundStyle(Color.green)
                            .lineStyle(StrokeStyle(lineWidth: 1.5))
                            .interpolationMethod(.monotone)
                        }
                    }
                    .chartXAxis(.hidden)
                    .chartYAxis(.hidden)
                    .frame(height: 54)
                }

                HStack {
                    Text(L10n.tr("network.today_traffic", fallback: "Today's Recorded Traffic"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("↓ \(MetricFormatters.dataVolume(network.todayDownloadBytes))  ↑ \(MetricFormatters.dataVolume(network.todayUploadBytes))")
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
