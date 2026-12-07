import SwiftUI
import Charts

struct MemoryDetailView: View {
    let engine: SystemTelemetryEngine
    let floatingManager: FloatingWindowManager

    var body: some View {
        let _ = engine.appLanguage
        let mem = engine.memory
        let tint = MetricTint.memory(mem.usageRatio)

        List {
            // Overview Section
            Section {
                HStack(spacing: 16) {
                    PercentageCircularGauge(
                        usage: mem.usageRatio,
                        tint: tint,
                        systemImage: "memorychip"
                    )

                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.tr("memory.used_percent", fallback: "Memory Usage"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(MetricFormatters.percent(mem.usageRatio, decimals: 1))
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                        Text("\(MetricFormatters.memory(mem.usedBytes)) / \(MetricFormatters.memory(mem.totalBytes))")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                Chart {
                    BarMark(x: .value("Bytes", Double(mem.activeBytes)), stacking: .standard)
                        .foregroundStyle(.indigo)
                    BarMark(x: .value("Bytes", Double(mem.wiredBytes)), stacking: .standard)
                        .foregroundStyle(.orange)
                    BarMark(x: .value("Bytes", Double(mem.compressedBytes)), stacking: .standard)
                        .foregroundStyle(.pink)
                    BarMark(x: .value("Bytes", Double(mem.inactiveBytes)), stacking: .standard)
                        .foregroundStyle(.teal)
                }
                .chartXScale(domain: 0...Double(max(mem.totalBytes, 1)))
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(height: 16)
                .padding(.vertical, 4)

                LabeledContent(L10n.tr("memory.physical_total", fallback: "Physical RAM")) {
                    Text(MetricFormatters.memory(mem.totalBytes))
                        .monospacedDigit()
                }

                LabeledContent(L10n.tr("common.used", fallback: "Used")) {
                    Text(MetricFormatters.memory(mem.usedBytes))
                        .monospacedDigit()
                }

                LabeledContent(L10n.tr("common.available", fallback: "Available")) {
                    Text(MetricFormatters.memory(mem.availableBytes))
                        .monospacedDigit()
                }

                LabeledContent(L10n.tr("common.peak", fallback: "Peak")) {
                    Text(MetricFormatters.percent(engine.peakMemoryUsage))
                        .monospacedDigit()
                }
            }

            // 60s Trend Chart
            Section(L10n.tr("memory.history_header", fallback: "60s Usage Trend")) {
                Chart(engine.memoryHistory) { point in
                    AreaMark(
                        x: .value("Time", point.timestamp),
                        y: .value("Usage", point.value * 100)
                    )
                    .foregroundStyle(tint.opacity(0.18))
                    .interpolationMethod(.monotone)

                    LineMark(
                        x: .value("Time", point.timestamp),
                        y: .value("Usage", point.value * 100)
                    )
                    .foregroundStyle(tint)
                    .interpolationMethod(.monotone)
                }
                .chartYScale(domain: 0...100)
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks(position: .trailing, values: [0, 50, 100]) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let num = value.as(Int.self) {
                                Text("\(num)%")
                                    .monospacedDigit()
                            }
                        }
                    }
                }
                .frame(height: 140)
                .padding(.vertical, 4)
            }

            // Memory Breakdown Section
            Section {
                LabeledContent {
                    Text(MetricFormatters.memory(mem.activeBytes))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("memory.active", fallback: "Active"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(.indigo)
                    }
                }

                LabeledContent {
                    Text(MetricFormatters.memory(mem.wiredBytes))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("memory.wired", fallback: "Wired (Kernel)"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(.orange)
                    }
                }

                LabeledContent {
                    Text(MetricFormatters.memory(mem.compressedBytes))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("memory.compressed", fallback: "Compressed"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(.pink)
                    }
                }

                LabeledContent {
                    Text(MetricFormatters.memory(mem.inactiveBytes))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("memory.inactive", fallback: "Cached / Inactive"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(.teal)
                    }
                }

                LabeledContent {
                    Text(MetricFormatters.memory(mem.freeBytes))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("memory.free", fallback: "Free"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(.secondary)
                    }
                }

                if mem.appAvailableBytes > 0 {
                    LabeledContent(L10n.tr("memory.app_headroom", fallback: "App Available Headroom")) {
                        Text(MetricFormatters.memory(mem.appAvailableBytes))
                            .monospacedDigit()
                    }
                }
            } header: {
                Text(L10n.tr("memory.breakdown", fallback: "Memory Breakdown"))
            } footer: {
                Text(L10n.tr("memory.note_pressure", fallback: "iOS caches files in inactive memory and reclaims them automatically when apps need RAM."))
            }

            ModuleFloatingWindowSection(
                mode: .memory,
                engine: engine,
                floatingManager: floatingManager
            )
        }
        .navigationTitle(L10n.tr("memory.title", fallback: "Memory"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
