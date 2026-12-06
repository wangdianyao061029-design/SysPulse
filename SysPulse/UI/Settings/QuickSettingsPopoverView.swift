import SwiftUI

/// Compact floating popover anchored to the top-right gear button on the Home dashboard.
struct QuickSettingsPopoverView: View {
    @Bindable var engine: SystemTelemetryEngine

    var body: some View {
        let _ = engine.appLanguage

        VStack(alignment: .leading, spacing: 14) {
            // Popover Header
            CardHeaderView(
                icon: "slider.horizontal.3",
                iconColor: .blue,
                title: L10n.tr("quick_settings.title", fallback: "Quick Settings"),
                showChevron: false
            )

            Divider()

            // 1. Refresh Interval Selector
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("settings.interval", fallback: "Refresh Interval"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    ForEach(RefreshIntervalOption.allCases) { option in
                        let isSelected = engine.refreshInterval == option
                        Button {
                            engine.refreshInterval = option
                        } label: {
                            Text(option.label)
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .foregroundStyle(isSelected ? Color.white : Color.primary)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(isSelected ? Color.blue : Color(.tertiarySystemFill))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider()

            // 2. Network Speed Unit Selector
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("settings.unit_speed", fallback: "Network Speed Unit"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                VStack(spacing: 6) {
                    ForEach(SpeedUnitPreference.allCases) { unit in
                        let isSelected = engine.speedUnit == unit
                        Button {
                            engine.speedUnit = unit
                        } label: {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(unit.title)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(example(for: unit))
                                        .font(.caption2)
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 6)
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.blue)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(isSelected ? Color.blue.opacity(0.12) : Color(.tertiarySystemGroupedBackground))
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 296)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color(.secondarySystemGroupedBackground))
    }

    private func example(for unit: SpeedUnitPreference) -> String {
        switch unit {
        case .bytesPerSecond:
            return L10n.tr("settings.unit_bytes_example", fallback: "Example: 1.85 MB/s")
        case .bitsPerSecond:
            return L10n.tr("settings.unit_bits_example", fallback: "Example: 14.80 Mbps")
        }
    }
}
