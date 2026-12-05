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
        // Refresh roughly every 15 minutes within iOS WidgetKit timeline budget.
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        let timeline = Timeline(entries: [entry], policy: .after(nextRefresh))
        completion(timeline)
    }

    /// Combines the latest App Group snapshot (for CPU & network speed) with live on-demand
    /// Memory, Storage, Thermal, and Device readings directly inside the widget process.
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

// MARK: - Medium Widget UI

private struct SysPulseMediumWidgetView: View {
    let entry: SysPulseWidgetEntry

    private var snap: WidgetSnapshot { entry.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header: Device Name + Thermal Pill
            HStack(spacing: 8) {
                Image(systemName: "waveform.path.ecg")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.blue)

                Text(snap.deviceName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text("· \(snap.chipName)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Image(systemName: snap.thermalLevel.symbolName)
                        .font(.caption2.weight(.semibold))
                    Text(snap.thermalLevel.title)
                        .font(.caption2.weight(.semibold))
                }
                .foregroundStyle(thermalColor(snap.thermalLevel))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(thermalColor(snap.thermalLevel).opacity(0.14), in: Capsule())
            }

            // 3 Core Gauges: CPU / Memory / Storage
            HStack(spacing: 12) {
                WidgetGaugeTile(
                    title: L10n.tr("cpu.title", fallback: "CPU"),
                    progress: snap.cpuUsage,
                    valueText: MetricFormatters.percent(snap.cpuUsage, decimals: 0),
                    subtitle: L10n.tr("widget.snapshot_label", fallback: "Snapshot"),
                    tint: .blue
                )

                WidgetGaugeTile(
                    title: L10n.tr("memory.title", fallback: "Memory"),
                    progress: snap.memoryUsage,
                    valueText: MetricFormatters.percent(snap.memoryUsage, decimals: 0),
                    subtitle: MetricFormatters.memory(snap.memoryUsedBytes),
                    tint: .indigo
                )

                WidgetGaugeTile(
                    title: L10n.tr("storage.title", fallback: "Storage"),
                    progress: snap.storageUsage,
                    valueText: MetricFormatters.percent(snap.storageUsage, decimals: 0),
                    subtitle: "\(L10n.tr("common.free", fallback: "Free")) \(MetricFormatters.storage(snap.storageAvailableBytes))",
                    tint: .cyan
                )
            }

            // Footer: Timestamp
            HStack {
                Text("\(L10n.tr("common.updated_at", fallback: "Updated")) \(MetricFormatters.timeOfDay(snap.updatedAt))")
                    .font(.system(size: 10))
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
                Spacer()
                Text(L10n.tr("app.name", fallback: "SysPulse"))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 2)
    }

    private func thermalColor(_ level: ThermalLevel) -> Color {
        switch level {
        case .nominal: return .green
        case .fair: return .yellow
        case .serious: return .orange
        case .critical: return .red
        }
    }
}

private struct WidgetGaugeTile: View {
    let title: String
    let progress: Double
    let valueText: String
    let subtitle: String
    let tint: Color

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                Circle()
                    .stroke(tint.opacity(0.18), lineWidth: 6)
                Circle()
                    .trim(from: 0, to: CGFloat(min(max(progress, 0), 1)))
                    .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(valueText)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
            .frame(width: 48, height: 48)

            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text(subtitle)
                .font(.system(size: 10))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
    }
}
