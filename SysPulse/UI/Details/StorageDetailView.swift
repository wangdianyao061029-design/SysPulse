import SwiftUI

struct StorageDetailView: View {
    let engine: SystemTelemetryEngine

    var body: some View {
        let storage = engine.storage
        let tint = MetricTint.storage(storage.usageRatio)

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AppleCard {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 20) {
                            CircularRingGauge(
                                progress: storage.usageRatio,
                                tint: tint,
                                lineWidth: 12,
                                size: 106,
                                centerText: MetricFormatters.percent(storage.usageRatio, decimals: 1),
                                caption: L10n.tr("common.used", fallback: "Used")
                            )

                            VStack(alignment: .leading, spacing: 6) {
                                KeyValueRow(
                                    label: L10n.tr("common.total", fallback: "Total"),
                                    value: MetricFormatters.storage(storage.totalBytes)
                                )
                                KeyValueRow(
                                    label: L10n.tr("storage.used_space", fallback: "Used Space"),
                                    value: MetricFormatters.storage(storage.usedBytes),
                                    dotColor: tint
                                )
                                KeyValueRow(
                                    label: L10n.tr("storage.available_important", fallback: "Available (System)"),
                                    value: MetricFormatters.storage(storage.availableImportantBytes),
                                    dotColor: .green
                                )
                            }
                        }

                        SegmentedCapacityBar(
                            segments: [
                                CapacitySegment(id: "used", value: Double(storage.usedBytes), color: tint),
                                CapacitySegment(id: "purgeable", value: Double(storage.purgeableBytes), color: .gray.opacity(0.45))
                            ],
                            total: Double(max(storage.totalBytes, 1)),
                            height: 16
                        )
                    }
                }

                AppleCard {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeaderView(
                            icon: "internaldrive.fill",
                            iconColor: tint,
                            title: L10n.tr("storage.breakdown", fallback: "Capacity Overview"),
                            showChevron: false
                        )

                        Divider()

                        KeyValueRow(
                            label: L10n.tr("storage.used_space", fallback: "Used Space"),
                            value: MetricFormatters.storage(storage.usedBytes),
                            dotColor: tint
                        )
                        KeyValueRow(
                            label: L10n.tr("storage.available_important", fallback: "Available (System)"),
                            value: MetricFormatters.storage(storage.availableImportantBytes),
                            dotColor: .green
                        )
                        KeyValueRow(
                            label: L10n.tr("storage.available_immediate", fallback: "Immediately Free"),
                            value: MetricFormatters.storage(storage.availableImmediateBytes),
                            dotColor: .mint
                        )
                        KeyValueRow(
                            label: L10n.tr("storage.purgeable", fallback: "Purgeable Cache"),
                            value: MetricFormatters.storage(storage.purgeableBytes),
                            dotColor: .gray
                        )
                        Divider()
                        KeyValueRow(
                            label: L10n.tr("common.total", fallback: "Total"),
                            value: MetricFormatters.storage(storage.totalBytes)
                        )

                        Text(L10n.tr("storage.note", fallback: "System available space aligns with iOS Settings and includes temporary caches that iOS can reclaim automatically."))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("storage.title", fallback: "Storage"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
