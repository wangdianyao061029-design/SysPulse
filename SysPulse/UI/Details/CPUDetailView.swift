import SwiftUI
import Charts

struct CPUDetailView: View {
    let engine: SystemTelemetryEngine

    private let coreColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        let cpu = engine.cpu
        let tint = MetricTint.cpu(cpu.totalUsage)

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Hero Overview Card
                AppleCard {
                    HStack(spacing: 20) {
                        CircularRingGauge(
                            progress: cpu.totalUsage,
                            tint: tint,
                            lineWidth: 12,
                            size: 106,
                            centerText: MetricFormatters.percent(cpu.totalUsage, decimals: 1),
                            caption: L10n.tr("cpu.usage_total", fallback: "Total Usage")
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            KeyValueRow(
                                label: L10n.tr("cpu.user", fallback: "User"),
                                value: MetricFormatters.percent(cpu.userUsage),
                                dotColor: .blue
                            )
                            KeyValueRow(
                                label: L10n.tr("cpu.system", fallback: "System"),
                                value: MetricFormatters.percent(cpu.systemUsage),
                                dotColor: .orange
                            )
                            KeyValueRow(
                                label: L10n.tr("cpu.idle", fallback: "Idle"),
                                value: MetricFormatters.percent(cpu.idleUsage),
                                dotColor: .gray.opacity(0.5)
                            )
                            Divider()
                            KeyValueRow(
                                label: L10n.tr("common.peak", fallback: "Peak"),
                                value: MetricFormatters.percent(engine.peakCPUUsage)
                            )
                        }
                    }
                }

                // 60s Trend Chart
                AppleCard {
                    VStack(alignment: .leading, spacing: 12) {
                        CardHeaderView(
                            icon: "waveform.path.ecg",
                            iconColor: tint,
                            title: L10n.tr("cpu.history_header", fallback: "60s Load Trend"),
                            trailingText: cpu.topologyDescription,
                            showChevron: false
                        )

                        Chart(engine.cpuHistory) { point in
                            AreaMark(
                                x: .value("Time", point.timestamp),
                                y: .value("Usage", point.value * 100)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [tint.opacity(0.28), tint.opacity(0.02)],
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
                        .frame(height: 150)
                    }
                }

                // Per-Core Utilization Grid
                AppleCard {
                    VStack(alignment: .leading, spacing: 12) {
                        CardHeaderView(
                            icon: "cpu.fill",
                            iconColor: .indigo,
                            title: L10n.tr("cpu.cores_header", fallback: "Per-Core Utilization"),
                            trailingText: "\(cpu.coreCount)",
                            showChevron: false
                        )

                        LazyVGrid(columns: coreColumns, spacing: 10) {
                            ForEach(cpu.cores) { core in
                                CoreUsageTile(core: core)
                            }
                        }

                        Text(L10n.tr("cpu.note_topology", fallback: "Core numbering follows kernel processor indices; P/E labels reflect system performance levels."))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("cpu.title", fallback: "CPU"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct CoreUsageTile: View {
    let core: CPUCoreUsage

    var body: some View {
        let color = MetricTint.core(core.kind)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("#\(core.id)")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)

                Text(core.kind.shortLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(color.opacity(0.14), in: Capsule())

                Spacer(minLength: 4)

                Text(MetricFormatters.percent(core.totalUsage, decimals: 0))
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color(.tertiarySystemFill))

                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(color)
                            .frame(width: geo.size.width * CGFloat(core.userUsage))
                        Rectangle()
                            .fill(Color.orange)
                            .frame(width: geo.size.width * CGFloat(core.systemUsage))
                    }
                    .clipShape(Capsule(style: .continuous))
                }
            }
            .frame(height: 8)
            .animation(.easeInOut(duration: 0.3), value: core.totalUsage)
        }
        .padding(10)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
