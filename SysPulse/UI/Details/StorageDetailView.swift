import SwiftUI
import Charts

struct StorageDetailView: View {
    let engine: SystemTelemetryEngine
    let floatingManager: FloatingWindowManager

    var body: some View {
        let _ = engine.appLanguage
        let storage = engine.storage
        let tint = MetricTint.storage(storage.usageRatio)

        List {
            // Overview Section
            Section {
                HStack(spacing: 16) {
                    Gauge(value: storage.usageRatio, in: 0...1) {
                        Image(systemName: "internaldrive")
                    } currentValueLabel: {
                        Text(MetricFormatters.percent(storage.usageRatio, decimals: 0))
                            .monospacedDigit()
                    }
                    .gaugeStyle(.accessoryCircularCapacity)
                    .tint(tint)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.tr("storage.used_space", fallback: "Used Space"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(MetricFormatters.storage(storage.usedBytes))
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                        Text("\(L10n.tr("common.total", fallback: "Total")): \(MetricFormatters.storage(storage.totalBytes))")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                Chart {
                    BarMark(x: .value("Bytes", Double(storage.usedBytes)), stacking: .standard)
                        .foregroundStyle(tint)
                    BarMark(x: .value("Bytes", Double(storage.purgeableBytes)), stacking: .standard)
                        .foregroundStyle(.secondary)
                }
                .chartXScale(domain: 0...Double(max(storage.totalBytes, 1)))
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(height: 16)
                .padding(.vertical, 4)
            }

            // Capacity Overview Section
            Section {
                LabeledContent {
                    Text(MetricFormatters.storage(storage.usedBytes))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("storage.used_space", fallback: "Used Space"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(tint)
                    }
                }

                LabeledContent {
                    Text(MetricFormatters.storage(storage.availableImportantBytes))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("storage.available_important", fallback: "Available (System)"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(.green)
                    }
                }

                LabeledContent {
                    Text(MetricFormatters.storage(storage.availableImmediateBytes))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("storage.available_immediate", fallback: "Immediately Free"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(.mint)
                    }
                }

                LabeledContent {
                    Text(MetricFormatters.storage(storage.purgeableBytes))
                        .monospacedDigit()
                } label: {
                    Label {
                        Text(L10n.tr("storage.purgeable", fallback: "Purgeable Cache"))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(.secondary)
                    }
                }

                LabeledContent(L10n.tr("common.total", fallback: "Total")) {
                    Text(MetricFormatters.storage(storage.totalBytes))
                        .monospacedDigit()
                }
            } header: {
                Text(L10n.tr("storage.breakdown", fallback: "Capacity Overview"))
            } footer: {
                Text(L10n.tr("storage.note", fallback: "System available space aligns with iOS Settings and includes temporary caches that iOS can reclaim automatically."))
            }

            ModuleFloatingWindowSection(
                mode: .storage,
                engine: engine,
                floatingManager: floatingManager
            )
        }
        .navigationTitle(L10n.tr("storage.title", fallback: "Storage"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
