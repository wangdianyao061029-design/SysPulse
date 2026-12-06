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

    var body: some View {
        let _ = engine.appLanguage

        NavigationStack {
            List {
                // 1. Device, OS Version, Chip & Uptime
                Section {
                    NavigationLink(value: DashboardDestination.device) {
                        HStack(spacing: 12) {
                            Image(systemName: engine.device.identifier.hasPrefix("iPad") ? "ipad" : "iphone")
                                .font(.title2)
                                .foregroundStyle(.tint)
                                .frame(width: 32)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(engine.device.marketingName)
                                    .font(.headline)
                                Text("\(engine.device.spec.chipName) · \(engine.device.osName) \(engine.device.osVersion)")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    LabeledContent(L10n.tr("device.uptime", fallback: "Uptime")) {
                        Text(MetricFormatters.uptime(engine.device.uptime))
                            .monospacedDigit()
                    }

                    LabeledContent(
                        L10n.tr("device.process_node", fallback: "Process Node"),
                        value: engine.device.spec.processNode
                    )
                }

                // 2. Performance (CPU & Memory)
                Section(L10n.tr("dashboard.section.performance", fallback: "Performance")) {
                    NavigationLink(value: DashboardDestination.cpu) {
                        HStack(spacing: 14) {
                            Gauge(value: engine.cpu.totalUsage, in: 0...1) {
                                Image(systemName: "cpu")
                            } currentValueLabel: {
                                Text(MetricFormatters.percent(engine.cpu.totalUsage, decimals: 0))
                                    .monospacedDigit()
                            }
                            .gaugeStyle(.accessoryCircularCapacity)
                            .tint(MetricTint.cpu(engine.cpu.totalUsage))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(L10n.tr("cpu.title", fallback: "CPU"))
                                    .font(.headline)
                                Text(engine.cpu.topologyDescription)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Text("\(L10n.tr("cpu.user", fallback: "User")) \(MetricFormatters.percent(engine.cpu.userUsage)) · \(L10n.tr("cpu.system", fallback: "System")) \(MetricFormatters.percent(engine.cpu.systemUsage))")
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    NavigationLink(value: DashboardDestination.memory) {
                        HStack(spacing: 14) {
                            Gauge(value: engine.memory.usageRatio, in: 0...1) {
                                Image(systemName: "memorychip")
                            } currentValueLabel: {
                                Text(MetricFormatters.percent(engine.memory.usageRatio, decimals: 0))
                                    .monospacedDigit()
                            }
                            .gaugeStyle(.accessoryCircularCapacity)
                            .tint(MetricTint.memory(engine.memory.usageRatio))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(L10n.tr("memory.title", fallback: "Memory"))
                                    .font(.headline)
                                Text("\(MetricFormatters.memory(engine.memory.usedBytes)) / \(MetricFormatters.memory(engine.memory.totalBytes))")
                                    .font(.subheadline)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                Text("\(L10n.tr("common.available", fallback: "Available")): \(MetricFormatters.memory(engine.memory.availableBytes))")
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                // 3. Storage & Thermal
                Section(L10n.tr("dashboard.section.system", fallback: "Storage & Thermal")) {
                    NavigationLink(value: DashboardDestination.storage) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label(L10n.tr("storage.title", fallback: "Storage"), systemImage: "internaldrive")
                                    .font(.headline)
                                Spacer()
                                Text(MetricFormatters.percent(engine.storage.usageRatio, decimals: 1))
                                    .font(.subheadline)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }

                            ProgressView(value: engine.storage.usageRatio)
                                .tint(MetricTint.storage(engine.storage.usageRatio))

                            HStack {
                                Text("\(L10n.tr("common.used", fallback: "Used")): \(MetricFormatters.storage(engine.storage.usedBytes))")
                                Spacer()
                                Text("\(L10n.tr("common.available", fallback: "Available")): \(MetricFormatters.storage(engine.storage.availableImportantBytes))")
                            }
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }

                    NavigationLink(value: DashboardDestination.thermal) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label(L10n.tr("thermal.title", fallback: "Thermal State"), systemImage: engine.thermalLevel.symbolName)
                                    .font(.headline)
                                Spacer()
                                Text(engine.thermalLevel.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(engine.thermalLevel.tintColor)
                            }

                            Gauge(value: Double(engine.thermalLevel.rawValue + 1), in: 0...4) {
                                EmptyView()
                            }
                            .gaugeStyle(.accessoryLinearCapacity)
                            .tint(engine.thermalLevel.tintColor)

                            Text(engine.thermalLevel.explanation)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        .padding(.vertical, 4)
                    }
                }

                // 4. Network Speed
                Section(L10n.tr("dashboard.section.connectivity", fallback: "Network & Device")) {
                    NavigationLink(value: DashboardDestination.network) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label(
                                    L10n.tr("network.title", fallback: "Network Speed"),
                                    systemImage: engine.network.interfaceType.symbolName
                                )
                                .font(.headline)
                                Spacer()
                                Text(engine.network.interfaceType.title)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            HStack(spacing: 16) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Label(L10n.tr("network.download", fallback: "Download"), systemImage: "arrow.down.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.blue)
                                    Text(MetricFormatters.speed(engine.network.downloadBytesPerSec, unit: engine.speedUnit))
                                        .font(.headline)
                                        .monospacedDigit()
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                VStack(alignment: .leading, spacing: 2) {
                                    Label(L10n.tr("network.upload", fallback: "Upload"), systemImage: "arrow.up.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.green)
                                    Text(MetricFormatters.speed(engine.network.uploadBytesPerSec, unit: engine.speedUnit))
                                        .font(.headline)
                                        .monospacedDigit()
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            if engine.networkHistory.count >= 2 {
                                Chart {
                                    ForEach(engine.networkHistory) { sample in
                                        AreaMark(
                                            x: .value("Time", sample.timestamp),
                                            y: .value("Download", sample.downloadBytesPerSec)
                                        )
                                        .foregroundStyle(.blue.opacity(0.18))
                                        .interpolationMethod(.monotone)

                                        LineMark(
                                            x: .value("Time", sample.timestamp),
                                            y: .value("Download", sample.downloadBytesPerSec),
                                            series: .value("Dir", "Down")
                                        )
                                        .foregroundStyle(.blue)
                                        .interpolationMethod(.monotone)

                                        LineMark(
                                            x: .value("Time", sample.timestamp),
                                            y: .value("Upload", sample.uploadBytesPerSec),
                                            series: .value("Dir", "Up")
                                        )
                                        .foregroundStyle(.green)
                                        .interpolationMethod(.monotone)
                                    }
                                }
                                .chartXAxis(.hidden)
                                .chartYAxis(.hidden)
                                .frame(height: 52)
                            }

                            HStack {
                                Text(L10n.tr("network.today_traffic", fallback: "Today's Recorded Traffic"))
                                Spacer()
                                Text("↓ \(MetricFormatters.dataVolume(engine.network.todayDownloadBytes))  ↑ \(MetricFormatters.dataVolume(engine.network.todayUploadBytes))")
                                    .monospacedDigit()
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle(L10n.tr("dashboard.title", fallback: "System Status"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        engine.togglePause()
                    } label: {
                        Label(
                            engine.isRunning
                                ? L10n.tr("dashboard.live", fallback: "Live")
                                : L10n.tr("dashboard.paused", fallback: "Paused"),
                            systemImage: engine.isRunning ? "pause.fill" : "play.fill"
                        )
                    }
                    .tint(engine.isRunning ? .green : .orange)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showQuickSettings.toggle()
                    } label: {
                        Image(systemName: "gearshape")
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
