import SwiftUI
import Charts

enum DashboardDestination: Hashable {
    case cpu
    case memory
    case storage
    case thermal
    case network
    case device
    case floatingSettings
}

struct DashboardView: View {
    let engine: SystemTelemetryEngine
    let floatingManager: FloatingWindowManager
    @State private var showQuickSettings = false
    @State private var globalFloatingHaptic = 0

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
                } header: {
                    ModuleSectionHeader(
                        title: L10n.tr("device.system_section", fallback: "Device & System"),
                        mode: .device,
                        engine: engine,
                        floatingManager: floatingManager
                    )
                }

                // 2. Performance (CPU & Memory, both 1-decimal circular gauges)
                Section {
                    NavigationLink(value: DashboardDestination.cpu) {
                        HStack(spacing: 14) {
                            PercentageCircularGauge(
                                usage: engine.cpu.totalUsage,
                                tint: MetricTint.cpu(engine.cpu.totalUsage),
                                systemImage: "cpu"
                            )

                            VStack(alignment: .leading, spacing: 3) {
                                Text(L10n.tr("cpu.usage_title", fallback: "CPU Usage"))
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
                            PercentageCircularGauge(
                                usage: engine.memory.usageRatio,
                                tint: MetricTint.memory(engine.memory.usageRatio),
                                systemImage: "memorychip"
                            )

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
                } header: {
                    ModuleSectionHeader(
                        title: L10n.tr("dashboard.section.performance", fallback: "Performance"),
                        mode: .performance,
                        engine: engine,
                        floatingManager: floatingManager
                    )
                }

                // 3. Storage (Standalone Section)
                Section {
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
                } header: {
                    ModuleSectionHeader(
                        title: L10n.tr("storage.title", fallback: "Storage"),
                        mode: .storage,
                        engine: engine,
                        floatingManager: floatingManager
                    )
                }

                // 4. Thermal State (Standalone Section)
                Section {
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
                } header: {
                    ModuleSectionHeader(
                        title: L10n.tr("thermal.title", fallback: "Thermal State"),
                        mode: .thermal,
                        engine: engine,
                        floatingManager: floatingManager
                    )
                }

                // 5. Network Speed
                Section {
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
                } header: {
                    ModuleSectionHeader(
                        title: L10n.tr("network.title", fallback: "Network Speed"),
                        mode: .network,
                        engine: engine,
                        floatingManager: floatingManager
                    )
                }

                // 6. Global Floating Window (Standalone Section)
                Section {
                    Button {
                        globalFloatingHaptic += 1
                        floatingManager.toggle(mode: .global, engine: engine)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: floatingManager.isModeActive(.global) ? "pip.exit" : "pip.enter")
                                .font(.title3)
                                .foregroundStyle(floatingManager.isModeActive(.global) ? Color.red : Color.accentColor)
                                .frame(width: 28)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(
                                    floatingManager.isModeActive(.global)
                                        ? L10n.tr("floating.global.stop", fallback: "Close Global Floating Window")
                                        : L10n.tr("floating.global.start", fallback: "Show Global Floating Window")
                                )
                                .font(.headline)
                                .foregroundStyle(floatingManager.isModeActive(.global) ? Color.red : Color.primary)

                                Text(
                                    L10n.tr(
                                        "floating.global.capabilities",
                                        fallback: "Can display live CPU usage, memory, network speed, thermal state, storage, and uptime."
                                    )
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .disabled(!floatingManager.isSupported)
                    .sensoryFeedback(.impact(flexibility: .soft), trigger: globalFloatingHaptic)

                    NavigationLink(value: DashboardDestination.floatingSettings) {
                        LabeledContent(L10n.tr("floating.customize.title", fallback: "Displayed Metrics")) {
                            Text(floatingManager.selectedGlobalMetrics.map(\.shortTitle).joined(separator: " · "))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    if let activeMode = floatingManager.activeMode, floatingManager.isActive {
                        LabeledContent(L10n.tr("floating.status.active", fallback: "Currently Floating")) {
                            Label(activeMode.title, systemImage: activeMode.symbolName)
                                .font(.subheadline)
                                .foregroundStyle(.green)
                        }
                    }

                    if let errorMessage = floatingManager.lastErrorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                } header: {
                    Text(L10n.tr("floating.section.title", fallback: "Global Floating Window"))
                } footer: {
                    Text(
                        L10n.tr(
                            "floating.section.footer",
                            fallback: "Powered by system Picture in Picture. Floats over Home Screen and other apps without interrupting audio; tapping another module switches content in place."
                        )
                    )
                }
            }
            .navigationTitle(L10n.tr("dashboard.title", fallback: "System Status"))
            .toolbar {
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
                case .floatingSettings:
                    FloatingWindowSettingsView(engine: engine, floatingManager: floatingManager)
                }
            }
        }
    }
}

// MARK: - Native Section Header with Per-Module Floating Window Button

private struct ModuleSectionHeader: View {
    let title: String
    let mode: FloatingOverlayMode
    let engine: SystemTelemetryEngine
    let floatingManager: FloatingWindowManager
    @State private var hapticTrigger = 0

    private var isActive: Bool {
        floatingManager.isModeActive(mode)
    }

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: 8)
            Button {
                hapticTrigger += 1
                floatingManager.toggle(mode: mode, engine: engine)
            } label: {
                Label(
                    isActive
                        ? L10n.tr("floating.button.close_short", fallback: "Close")
                        : L10n.tr("floating.button.open_short", fallback: "Float"),
                    systemImage: isActive ? "pip.exit" : "pip.enter"
                )
                .font(.caption.weight(.medium))
                .textCase(nil)
            }
            .buttonStyle(.borderless)
            .tint(isActive ? Color.red : Color.accentColor)
            .disabled(!floatingManager.isSupported)
            .sensoryFeedback(.impact(flexibility: .soft), trigger: hapticTrigger)
        }
    }
}

// MARK: - Native Global Floating Window Metric Customization Page

struct FloatingWindowSettingsView: View {
    let engine: SystemTelemetryEngine
    let floatingManager: FloatingWindowManager
    @State private var hapticTrigger = 0

    var body: some View {
        let _ = engine.appLanguage

        Form {
            Section {
                ForEach(FloatingMetricItem.allCases) { item in
                    let isSelected = floatingManager.selectedGlobalMetrics.contains(item)
                    let isLastSelected = isSelected && floatingManager.selectedGlobalMetrics.count == 1

                    Toggle(isOn: Binding(
                        get: { isSelected },
                        set: { _ in
                            floatingManager.toggleMetric(item)
                        }
                    )) {
                        Label(item.title, systemImage: item.symbolName)
                    }
                    .disabled(isLastSelected)
                }
            } header: {
                Text(L10n.tr("floating.customize.header", fallback: "Select Metrics for Global Floating Window"))
            } footer: {
                Text(L10n.tr("floating.customize.footer", fallback: "At least one metric must remain selected. Changes take effect immediately on the active floating window."))
            }

            Section {
                Button {
                    hapticTrigger += 1
                    floatingManager.toggle(mode: .global, engine: engine)
                } label: {
                    Label(
                        floatingManager.isModeActive(.global)
                            ? L10n.tr("floating.global.stop", fallback: "Close Global Floating Window")
                            : L10n.tr("floating.global.start", fallback: "Show Global Floating Window"),
                        systemImage: floatingManager.isModeActive(.global) ? "pip.exit" : "pip.enter"
                    )
                    .foregroundStyle(floatingManager.isModeActive(.global) ? Color.red : Color.accentColor)
                }
                .disabled(!floatingManager.isSupported)
                .sensoryFeedback(.impact(flexibility: .soft), trigger: hapticTrigger)
            }
        }
        .navigationTitle(L10n.tr("floating.customize.title", fallback: "Displayed Metrics"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Reusable Native 1-Decimal Circular Gauge (CPU & Memory)

struct PercentageCircularGauge: View {
    let usage: Double
    let tint: Color
    let systemImage: String
    var labelOverride: String? = nil

    private var displayText: String {
        labelOverride ?? MetricFormatters.percent(usage, decimals: 1)
    }

    var body: some View {
        Gauge(value: min(max(usage, 0), 1), in: 0...1) {
            Image(systemName: systemImage)
        } currentValueLabel: {
            Text(displayText)
                .font(.caption.weight(.semibold))
                .fontWidth(.condensed)
                .monospacedDigit()
                .lineLimit(1)
                .allowsTightening(true)
                .minimumScaleFactor(0.5)
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .tint(tint)
    }
}
