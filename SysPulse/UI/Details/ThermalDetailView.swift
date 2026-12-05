import SwiftUI

struct ThermalDetailView: View {
    let engine: SystemTelemetryEngine

    var body: some View {
        let current = engine.thermalLevel

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Hero Status Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 14) {
                            Image(systemName: current.symbolName)
                                .font(.system(size: 32, weight: .semibold))
                                .foregroundStyle(current.tintColor)
                                .frame(width: 56, height: 56)
                                .background(current.tintColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                            VStack(alignment: .leading, spacing: 4) {
                                Text(current.title)
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(.primary)

                                Text(current.explanation)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        HStack(spacing: 8) {
                            ForEach(ThermalLevel.allCases) { step in
                                let isReached = step.rawValue <= current.rawValue
                                Capsule(style: .continuous)
                                    .fill(isReached ? current.tintColor : Color(.tertiarySystemFill))
                                    .frame(height: 10)
                            }
                        }
                    }
                }

                // 4-Level Scale Reference Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 12) {
                        CardHeaderView(
                            icon: "thermometer.medium",
                            iconColor: current.tintColor,
                            title: L10n.tr("thermal.scale_header", fallback: "Thermal Levels"),
                            showChevron: false
                        )

                        Divider()

                        ForEach(ThermalLevel.allCases) { level in
                            let isCurrent = level == current
                            HStack(alignment: .top, spacing: 10) {
                                Circle()
                                    .fill(level.tintColor)
                                    .frame(width: 10, height: 10)
                                    .padding(.top, 5)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(level.title)
                                            .font(.subheadline.weight(isCurrent ? .bold : .medium))
                                            .foregroundStyle(.primary)

                                        if isCurrent {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.caption)
                                                .foregroundStyle(level.tintColor)
                                        }
                                    }

                                    Text(level.explanation)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 3)
                        }

                        Text(L10n.tr("thermal.note_api", fallback: "Uses Apple's official ProcessInfo.thermalState API (App Store compliant)."))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                    }
                }

                // Session Thermal Log Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeaderView(
                            icon: "clock.arrow.circlepath",
                            iconColor: .blue,
                            title: L10n.tr("thermal.log_header", fallback: "Session Thermal Log"),
                            trailingText: "\(engine.thermalEvents.count)",
                            showChevron: false
                        )

                        Divider()

                        ForEach(engine.thermalEvents) { event in
                            HStack {
                                Circle()
                                    .fill(event.level.tintColor)
                                    .frame(width: 8, height: 8)
                                Text(event.level.title)
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                Text(MetricFormatters.timeOfDay(event.timestamp))
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("thermal.title", fallback: "Thermal State"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
