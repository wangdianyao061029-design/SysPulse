import SwiftUI
import Charts

struct NetworkDetailView: View {
    let engine: SystemTelemetryEngine
    let floatingManager: FloatingWindowManager

    var body: some View {
        let _ = engine.appLanguage
        let net = engine.network
        let unit = engine.speedUnit

        List {
            // Live Speed Section
            Section {
                LabeledContent {
                    Text(net.interfaceType.title)
                } label: {
                    Label(L10n.tr("network.title", fallback: "Network Speed"), systemImage: net.interfaceType.symbolName)
                }

                LabeledContent {
                    Text(MetricFormatters.speed(net.downloadBytesPerSec, unit: unit))
                        .font(.headline)
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("network.download", fallback: "Download"))
                    } icon: {
                        Image(systemName: "arrow.down.circle.fill")
                            .foregroundStyle(.blue)
                    }
                }

                LabeledContent {
                    Text(MetricFormatters.speed(net.uploadBytesPerSec, unit: unit))
                        .font(.headline)
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("network.upload", fallback: "Upload"))
                    } icon: {
                        Image(systemName: "arrow.up.circle.fill")
                            .foregroundStyle(.green)
                    }
                }

                LabeledContent(L10n.tr("network.peak_download", fallback: "Peak Download")) {
                    Text(MetricFormatters.speed(engine.peakDownloadBytesPerSec, unit: unit))
                        .monospacedDigit()
                }

                LabeledContent(L10n.tr("network.peak_upload", fallback: "Peak Upload")) {
                    Text(MetricFormatters.speed(engine.peakUploadBytesPerSec, unit: unit))
                        .monospacedDigit()
                }
            }

            // 60s Dual-Series Speed Waveform
            Section(L10n.tr("network.history_header", fallback: "60s Speed Waveform")) {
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
                            series: .value("Direction", "Download")
                        )
                        .foregroundStyle(.blue)
                        .interpolationMethod(.monotone)

                        LineMark(
                            x: .value("Time", sample.timestamp),
                            y: .value("Upload", sample.uploadBytesPerSec),
                            series: .value("Direction", "Upload")
                        )
                        .foregroundStyle(.green)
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
                                    .monospacedDigit()
                            }
                        }
                    }
                }
                .frame(height: 160)
                .padding(.vertical, 4)

                HStack(spacing: 16) {
                    Label(L10n.tr("network.download", fallback: "Download"), systemImage: "circle.fill")
                        .font(.caption)
                        .foregroundStyle(.blue)
                    Label(L10n.tr("network.upload", fallback: "Upload"), systemImage: "circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }

            // Traffic Statistics Section
            Section {
                LabeledContent(L10n.tr("network.today_traffic", fallback: "Today's Recorded Traffic")) {
                    Text("↓ \(MetricFormatters.dataVolume(net.todayDownloadBytes))  ↑ \(MetricFormatters.dataVolume(net.todayUploadBytes))")
                        .monospacedDigit()
                }

                LabeledContent {
                    Text("↓ \(MetricFormatters.dataVolume(net.wifiReceivedSinceBoot))  ↑ \(MetricFormatters.dataVolume(net.wifiSentSinceBoot))")
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("network.wifi_traffic", fallback: "Wi-Fi Interface"))
                    } icon: {
                        Image(systemName: "wifi")
                            .foregroundStyle(.blue)
                    }
                }

                LabeledContent {
                    Text("↓ \(MetricFormatters.dataVolume(net.cellularReceivedSinceBoot))  ↑ \(MetricFormatters.dataVolume(net.cellularSentSinceBoot))")
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("network.cellular_traffic", fallback: "Cellular Interface"))
                    } icon: {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                            .foregroundStyle(.green)
                    }
                }

                LabeledContent(L10n.tr("common.total", fallback: "Total")) {
                    Text("↓ \(MetricFormatters.dataVolume(net.totalReceivedSinceBoot))  ↑ \(MetricFormatters.dataVolume(net.totalSentSinceBoot))")
                        .monospacedDigit()
                }
            } header: {
                Text(L10n.tr("network.boot_traffic", fallback: "Traffic Since Boot"))
            } footer: {
                Text(L10n.tr("network.zero_permission_note", fallback: "Passive kernel interface counters (getifaddrs) — zero network or location permissions required."))
            }

            ModuleFloatingWindowSection(
                mode: .network,
                engine: engine,
                floatingManager: floatingManager
            )
        }
        .navigationTitle(L10n.tr("network.title", fallback: "Network Speed"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
