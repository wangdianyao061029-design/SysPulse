import SwiftUI
import Charts

struct NetworkDetailView: View {
    let engine: SystemTelemetryEngine

    var body: some View {
        let net = engine.network
        let unit = engine.speedUnit

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Live Speed Hero Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 14) {
                        CardHeaderView(
                            icon: net.interfaceType.symbolName,
                            iconColor: net.interfaceType == .offline ? .gray : .green,
                            title: net.interfaceType.title,
                            trailingText: unit == .bytesPerSecond ? "B/s" : "bps",
                            showChevron: false
                        )

                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Label(L10n.tr("network.download", fallback: "Download"), systemImage: "arrow.down.circle.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.blue)
                                Text(MetricFormatters.speed(net.downloadBytesPerSec, unit: unit))
                                    .font(.title2.weight(.bold))
                                    .monospacedDigit()
                                    .minimumScaleFactor(0.7)
                                    .lineLimit(1)
                                Text("\(L10n.tr("common.peak", fallback: "Peak")): \(MetricFormatters.speed(engine.peakDownloadBytesPerSec, unit: unit))")
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                            VStack(alignment: .leading, spacing: 4) {
                                Label(L10n.tr("network.upload", fallback: "Upload"), systemImage: "arrow.up.circle.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.green)
                                Text(MetricFormatters.speed(net.uploadBytesPerSec, unit: unit))
                                    .font(.title2.weight(.bold))
                                    .monospacedDigit()
                                    .minimumScaleFactor(0.7)
                                    .lineLimit(1)
                                Text("\(L10n.tr("common.peak", fallback: "Peak")): \(MetricFormatters.speed(engine.peakUploadBytesPerSec, unit: unit))")
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }

                // 60s Dual-Series Speed Chart
                AppleCard {
                    VStack(alignment: .leading, spacing: 12) {
                        CardHeaderView(
                            icon: "waveform",
                            iconColor: .blue,
                            title: L10n.tr("network.history_header", fallback: "60s Speed Waveform"),
                            showChevron: false
                        )

                        Chart {
                            ForEach(engine.networkHistory) { sample in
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
                                    series: .value("Direction", "Download")
                                )
                                .foregroundStyle(Color.blue)
                                .lineStyle(StrokeStyle(lineWidth: 2))
                                .interpolationMethod(.monotone)

                                LineMark(
                                    x: .value("Time", sample.timestamp),
                                    y: .value("Upload", sample.uploadBytesPerSec),
                                    series: .value("Direction", "Upload")
                                )
                                .foregroundStyle(Color.green)
                                .lineStyle(StrokeStyle(lineWidth: 2))
                                .interpolationMethod(.monotone)
                            }
                        }
                        .chartXAxis(.hidden)
                        .chartYAxis {
                            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                                AxisGridLine()
                                AxisValueLabel {
                                    if let bytesPerSec = value.as(Double.self) {
                                        Text(MetricFormatters.speed(bytesPerSec, unit: unit))
                                            .font(.caption2)
                                            .monospacedDigit()
                                    }
                                }
                            }
                        }
                        .frame(height: 160)

                        HStack(spacing: 16) {
                            Label(L10n.tr("network.download", fallback: "Download"), systemImage: "circle.fill")
                                .font(.caption2)
                                .foregroundStyle(.blue)
                            Label(L10n.tr("network.upload", fallback: "Upload"), systemImage: "circle.fill")
                                .font(.caption2)
                                .foregroundStyle(.green)
                        }
                    }
                }

                // Traffic Statistics Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeaderView(
                            icon: "arrow.up.arrow.down.circle.fill",
                            iconColor: .teal,
                            title: L10n.tr("network.boot_traffic", fallback: "Traffic Since Boot"),
                            showChevron: false
                        )

                        Divider()

                        KeyValueRow(
                            label: L10n.tr("network.today_traffic", fallback: "Today's Recorded Traffic"),
                            value: "↓ \(MetricFormatters.dataVolume(net.todayDownloadBytes))  ↑ \(MetricFormatters.dataVolume(net.todayUploadBytes))"
                        )
                        KeyValueRow(
                            label: L10n.tr("network.wifi_traffic", fallback: "Wi-Fi Interface"),
                            value: "↓ \(MetricFormatters.dataVolume(net.wifiReceivedSinceBoot))  ↑ \(MetricFormatters.dataVolume(net.wifiSentSinceBoot))",
                            dotColor: .blue
                        )
                        KeyValueRow(
                            label: L10n.tr("network.cellular_traffic", fallback: "Cellular Interface"),
                            value: "↓ \(MetricFormatters.dataVolume(net.cellularReceivedSinceBoot))  ↑ \(MetricFormatters.dataVolume(net.cellularSentSinceBoot))",
                            dotColor: .green
                        )
                        Divider()
                        KeyValueRow(
                            label: L10n.tr("common.total", fallback: "Total"),
                            value: "↓ \(MetricFormatters.dataVolume(net.totalReceivedSinceBoot))  ↑ \(MetricFormatters.dataVolume(net.totalSentSinceBoot))"
                        )

                        Text(L10n.tr("network.zero_permission_note", fallback: "Passive kernel interface counters (getifaddrs) — zero network or location permissions required."))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("network.title", fallback: "Network Speed"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
