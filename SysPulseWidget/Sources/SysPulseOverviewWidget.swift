import WidgetKit
import SwiftUI

struct SysPulseWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct SysPulseOverviewProvider: TimelineProvider {
    func placeholder(in context: Context) -> SysPulseWidgetEntry {
        SysPulseWidgetEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (SysPulseWidgetEntry) -> Void) {
        let snapshot = context.isPreview ? .placeholder : buildCurrentSnapshot()
        completion(SysPulseWidgetEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SysPulseWidgetEntry>) -> Void) {
        let now = Date()
        let entry = SysPulseWidgetEntry(date: now, snapshot: buildCurrentSnapshot())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        let timeline = Timeline(entries: [entry], policy: .after(nextRefresh))
        completion(timeline)
    }

    private func buildCurrentSnapshot() -> WidgetSnapshot {
        let saved = SharedSnapshotStore.shared.loadSnapshot()
        let memory = MemoryMonitor().sample()
        let storage = StorageMonitor.sample()
        let thermal = ThermalMonitor.currentLevel()
        let device = DeviceMonitor.readDeviceInfo()

        return WidgetSnapshot(
            updatedAt: Date(),
            deviceName: device.marketingName,
            chipName: device.spec.chipName,
            cpuUsage: saved?.cpuUsage ?? 0,
            memoryUsage: memory.usageRatio,
            memoryUsedBytes: memory.usedBytes,
            memoryTotalBytes: memory.totalBytes,
            storageUsage: storage.usageRatio,
            storageAvailableBytes: storage.availableImportantBytes,
            storageTotalBytes: storage.totalBytes,
            thermalLevel: thermal,
            downloadBytesPerSec: saved?.downloadBytesPerSec ?? 0,
            uploadBytesPerSec: saved?.uploadBytesPerSec ?? 0
        )
    }
}

struct SysPulseOverviewWidget: Widget {
    let kind: String = AppGroupConfig.widgetKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SysPulseOverviewProvider()) { entry in
            SysPulseMediumWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName(L10n.tr("widget.display_name", fallback: "System Overview"))
        .description(L10n.tr("widget.description", fallback: "View CPU, Memory, Storage, and Thermal status at a glance."))
        .supportedFamilies([.systemMedium])
    }
}

// MARK: - Pure Native Medium Widget UI

private struct SysPulseMediumWidgetView: View {
    let entry: SysPulseWidgetEntry

    private var snap: WidgetSnapshot { entry.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label {
                    Text(snap.deviceName)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                } icon: {
                    Image(systemName: "waveform.path.ecg")
                        .foregroundStyle(.tint)
                }

                Spacer(minLength: 4)

                Label(snap.thermalLevel.title, systemImage: snap.thermalLevel.symbolName)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(snap.thermalLevel.tintColor)
            }

            HStack(spacing: 12) {
                WidgetGaugeColumn(
                    title: L10n.tr("cpu.title", fallback: "CPU"),
                    progress: snap.cpuUsage,
                    subtitle: L10n.tr("widget.snapshot_label", fallback: "Snapshot"),
                    tint: MetricTint.cpu(snap.cpuUsage)
                )

                WidgetGaugeColumn(
                    title: L10n.tr("memory.title", fallback: "Memory"),
                    progress: snap.memoryUsage,
                    subtitle: MetricFormatters.memory(snap.memoryUsedBytes),
                    tint: MetricTint.memory(snap.memoryUsage)
                )

                WidgetGaugeColumn(
                    title: L10n.tr("storage.title", fallback: "Storage"),
                    progress: snap.storageUsage,
                    subtitle: "\(L10n.tr("common.free", fallback: "Free")) \(MetricFormatters.storage(snap.storageAvailableBytes))",
                    tint: MetricTint.storage(snap.storageUsage)
                )
            }

            HStack {
                Text("\(L10n.tr("common.updated_at", fallback: "Updated")) \(MetricFormatters.timeOfDay(snap.updatedAt))")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
                Spacer()
                Text(L10n.tr("app.name", fallback: "SysPulse"))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

private struct WidgetGaugeColumn: View {
    let title: String
    let progress: Double
    let subtitle: String
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Gauge(value: min(max(progress, 0), 1), in: 0...1) {
                Text(title)
            } currentValueLabel: {
                Text(MetricFormatters.percent(progress, decimals: 0))
                    .monospacedDigit()
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(tint)

            Text(title)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)

            Text(subtitle)
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
    }
}
