import SwiftUI
import Charts

struct CPUDetailView: View {
    let engine: SystemTelemetryEngine

    private let coreColumns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        let _ = engine.appLanguage
        let cpu = engine.cpu
        let tint = MetricTint.cpu(cpu.totalUsage)

        List {
            // 1. Per-Core Utilization Section (Top, 2-Column Grid, 1-Decimal Precision)
            Section {
                LazyVGrid(columns: coreColumns, spacing: 12) {
                    ForEach(cpu.cores) { core in
                        let color = MetricTint.core(core.kind)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 4) {
                                Text("#\(core.id)")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                Text(core.kind.shortLabel)
                                    .font(.caption)
                                    .foregroundStyle(color)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text(MetricFormatters.percent(core.totalUsage, decimals: 1))
                                    .font(.subheadline)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }

                            ProgressView(value: core.totalUsage)
                                .tint(color)
                        }
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("\(L10n.tr("cpu.cores_header", fallback: "Per-Core Utilization")) (\(cpu.coreCount))")
            } footer: {
                Text(L10n.tr("cpu.note_topology", fallback: "Core numbering follows kernel processor indices; P/E labels reflect system performance levels."))
            }

            // 2. Hero Overview & Breakdown Section
            Section {
                HStack(spacing: 16) {
                    Gauge(value: cpu.totalUsage, in: 0...1) {
                        Image(systemName: "cpu")
                    } currentValueLabel: {
                        Text(MetricFormatters.percent(cpu.totalUsage, decimals: 1))
                            .monospacedDigit()
                            .minimumScaleFactor(0.55)
                            .lineLimit(1)
                    }
                    .gaugeStyle(.accessoryCircularCapacity)
                    .tint(tint)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.tr("cpu.usage_total", fallback: "Total Usage"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(MetricFormatters.percent(cpu.totalUsage, decimals: 1))
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                        Text(cpu.topologyDescription)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                LabeledContent {
                    Text(MetricFormatters.percent(cpu.userUsage, decimals: 1))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("cpu.user", fallback: "User"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(.blue)
                    }
                }

                LabeledContent {
                    Text(MetricFormatters.percent(cpu.systemUsage, decimals: 1))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("cpu.system", fallback: "System"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(.orange)
                    }
                }

                LabeledContent {
                    Text(MetricFormatters.percent(cpu.idleUsage, decimals: 1))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("cpu.idle", fallback: "Idle"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(.secondary)
                    }
                }

                LabeledContent(L10n.tr("common.peak", fallback: "Peak")) {
                    Text(MetricFormatters.percent(engine.peakCPUUsage, decimals: 1))
                        .monospacedDigit()
                }
            }

            // 3. 60s Trend Chart Section
            Section(L10n.tr("cpu.history_header", fallback: "60s Load Trend")) {
                Chart(engine.cpuHistory) { point in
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
                .frame(height: 150)
                .padding(.vertical, 4)
            }
        }
        .navigationTitle(L10n.tr("cpu.title", fallback: "CPU"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
