import SwiftUI
import Charts

struct MemoryDetailView: View {
    let engine: SystemTelemetryEngine

    var body: some View {
        let mem = engine.memory
        let tint = MetricTint.memory(mem.usageRatio)

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Hero Overview Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 20) {
                            CircularRingGauge(
                                progress: mem.usageRatio,
                                tint: tint,
                                lineWidth: 12,
                                size: 106,
                                centerText: MetricFormatters.percent(mem.usageRatio, decimals: 1),
                                caption: L10n.tr("memory.used_percent", fallback: "Memory Usage")
                            )

                            VStack(alignment: .leading, spacing: 6) {
                                KeyValueRow(
                                    label: L10n.tr("memory.physical_total", fallback: "Physical RAM"),
                                    value: MetricFormatters.memory(mem.totalBytes)
                                )
                                KeyValueRow(
                                    label: L10n.tr("common.used", fallback: "Used"),
                                    value: MetricFormatters.memory(mem.usedBytes)
                                )
                                KeyValueRow(
                                    label: L10n.tr("common.available", fallback: "Available"),
                                    value: MetricFormatters.memory(mem.availableBytes)
                                )
                                KeyValueRow(
                                    label: L10n.tr("common.peak", fallback: "Peak"),
                                    value: MetricFormatters.percent(engine.peakMemoryUsage)
                                )
                            }
                        }

                        SegmentedCapacityBar(
                            segments: [
                                CapacitySegment(id: "active", value: Double(mem.activeBytes), color: .indigo),
                                CapacitySegment(id: "wired", value: Double(mem.wiredBytes), color: .orange),
                                CapacitySegment(id: "compressed", value: Double(mem.compressedBytes), color: .pink),
                                CapacitySegment(id: "inactive", value: Double(mem.inactiveBytes), color: .teal.opacity(0.65))
                            ],
                            total: Double(max(mem.totalBytes, 1)),
                            height: 14
                        )
                    }
                }

                // 60s Trend Chart
                AppleCard {
                    VStack(alignment: .leading, spacing: 12) {
                        CardHeaderView(
                            icon: "chart.xyaxis.line",
                            iconColor: tint,
                            title: L10n.tr("memory.history_header", fallback: "60s Usage Trend"),
                            showChevron: false
                        )

                        Chart(engine.memoryHistory) { point in
                            AreaMark(
                                x: .value("Time", point.timestamp),
                                y: .value("Usage", point.value * 100)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [tint.opacity(0.26), tint.opacity(0.02)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .interpolationMethod(.monotone)

                            LineMark(
                                x: .value("Time", point.timestamp),
                                y: .value("Usage", point.value * 100)
                            )
                            .foregroundStyle(tint)
                            .lineStyle(StrokeStyle(lineWidth: 2))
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
                                            .font(.caption2)
                                            .monospacedDigit()
                                    }
                                }
                            }
                        }
                        .frame(height: 140)
                    }
                }

                // Breakdown Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeaderView(
                            icon: "list.bullet.rectangle",
                            iconColor: .indigo,
                            title: L10n.tr("memory.breakdown", fallback: "Memory Breakdown"),
                            showChevron: false
                        )

                        Divider()

                        KeyValueRow(
                            label: L10n.tr("memory.active", fallback: "Active"),
                            value: MetricFormatters.memory(mem.activeBytes),
                            dotColor: .indigo
                        )
                        KeyValueRow(
                            label: L10n.tr("memory.wired", fallback: "Wired (Kernel)"),
                            value: MetricFormatters.memory(mem.wiredBytes),
                            dotColor: .orange
                        )
                        KeyValueRow(
                            label: L10n.tr("memory.compressed", fallback: "Compressed"),
                            value: MetricFormatters.memory(mem.compressedBytes),
                            dotColor: .pink
                        )
                        KeyValueRow(
                            label: L10n.tr("memory.inactive", fallback: "Cached / Inactive"),
                            value: MetricFormatters.memory(mem.inactiveBytes),
                            dotColor: .teal
                        )
                        KeyValueRow(
                            label: L10n.tr("memory.free", fallback: "Free"),
                            value: MetricFormatters.memory(mem.freeBytes),
                            dotColor: .gray.opacity(0.5)
                        )

                        if mem.appAvailableBytes > 0 {
                            Divider()
                            KeyValueRow(
                                label: L10n.tr("memory.app_headroom", fallback: "App Available Headroom"),
                                value: MetricFormatters.memory(mem.appAvailableBytes)
                            )
                        }

                        Text(L10n.tr("memory.note_pressure", fallback: "iOS caches files in inactive memory and reclaims them automatically when apps need RAM."))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("memory.title", fallback: "Memory"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
