import SwiftUI

struct SettingsView: View {
    @Bindable var engine: SystemTelemetryEngine
    @State private var showResetBanner = false

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Sampling & Display Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeaderView(
                            icon: "slider.horizontal.3",
                            iconColor: .blue,
                            title: L10n.tr("settings.sampling_section", fallback: "Sampling & Display"),
                            showChevron: false
                        )

                        Divider()

                        NavigationLink {
                            RefreshIntervalPickerView(selection: $engine.refreshInterval)
                        } label: {
                            SettingsNavRow(
                                label: L10n.tr("settings.interval", fallback: "Refresh Interval"),
                                value: engine.refreshInterval.label
                            )
                        }
                        .buttonStyle(.plain)

                        Divider()

                        NavigationLink {
                            SpeedUnitPickerView(selection: $engine.speedUnit)
                        } label: {
                            SettingsNavRow(
                                label: L10n.tr("settings.unit_speed", fallback: "Network Speed Unit"),
                                value: engine.speedUnit.title
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Session Data Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeaderView(
                            icon: "arrow.counterclockwise",
                            iconColor: .orange,
                            title: L10n.tr("settings.session_section", fallback: "Session Data"),
                            showChevron: false
                        )

                        Divider()

                        Button {
                            engine.resetSessionMetrics()
                            showResetBanner = true
                        } label: {
                            HStack {
                                Text(L10n.tr("settings.reset_peaks", fallback: "Reset Session Peaks & Today Traffic"))
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.red)
                                Spacer()
                                Image(systemName: "trash")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.red.opacity(0.85))
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if showResetBanner {
                            Text(L10n.tr("settings.reset_confirm", fallback: "Session peaks and today's traffic counters have been reset."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                // About & Compliance Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeaderView(
                            icon: "lock.shield.fill",
                            iconColor: .green,
                            title: L10n.tr("settings.about_section", fallback: "About & Compliance"),
                            showChevron: false
                        )

                        Divider()

                        KeyValueRow(
                            label: L10n.tr("settings.build_mode", fallback: "Build Mode"),
                            value: AppGroupConfig.isSideloadBuild
                                ? L10n.tr("settings.build_sideload", fallback: "Sideload (Free Apple ID Ready)")
                                : L10n.tr("settings.build_appstore", fallback: "App Store (WidgetKit & App Group)"),
                            isMonospaced: false
                        )

                        KeyValueRow(
                            label: L10n.tr("settings.version", fallback: "App Version"),
                            value: appVersion
                        )

                        Divider()

                        VStack(alignment: .leading, spacing: 4) {
                            Label(L10n.tr("settings.privacy_title", fallback: "Zero Data Collection"), systemImage: "checkmark.shield.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.green)
                            Text(L10n.tr("settings.privacy_desc", fallback: "All telemetry is computed locally on-device using public iOS APIs. Nothing leaves your iPhone."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 2)
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("settings.title", fallback: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Unified Settings Sub-Option Views

private struct SettingsNavRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.primary)

            Spacer(minLength: 8)

            Text(value)
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
    }
}

private struct RefreshIntervalPickerView: View {
    @Binding var selection: RefreshIntervalOption

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                AppleCard {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(RefreshIntervalOption.allCases.enumerated()), id: \.element.id) { index, option in
                            if index > 0 {
                                Divider()
                                    .padding(.vertical, 6)
                            }
                            Button {
                                selection = option
                            } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(option.label)
                                            .font(.subheadline.weight(.semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(.primary)
                                        Text(subtitle(for: option))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if selection == option {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(.blue)
                                    }
                                }
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Text(L10n.tr("settings.interval_desc", fallback: "Controls how often CPU, memory, and network metrics are sampled in the foreground."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("settings.interval", fallback: "Refresh Interval"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func subtitle(for option: RefreshIntervalOption) -> String {
        switch option {
        case .halfSecond:
            return L10n.tr("settings.interval.0_5", fallback: "Fastest response, slightly higher overhead")
        case .oneSecond:
            return L10n.tr("settings.interval.1", fallback: "Recommended · Balanced real-time monitoring")
        case .twoSeconds:
            return L10n.tr("settings.interval.2", fallback: "Lower power usage for longer sessions")
        case .fiveSeconds:
            return L10n.tr("settings.interval.5", fallback: "Ultra-low overhead periodic sampling")
        }
    }
}

private struct SpeedUnitPickerView: View {
    @Binding var selection: SpeedUnitPreference

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                AppleCard {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(SpeedUnitPreference.allCases.enumerated()), id: \.element.id) { index, unit in
                            if index > 0 {
                                Divider()
                                    .padding(.vertical, 6)
                            }
                            Button {
                                selection = unit
                            } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(unit.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Text(example(for: unit))
                                            .font(.caption)
                                            .monospacedDigit()
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if selection == unit {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(.blue)
                                    }
                                }
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Text(L10n.tr("settings.unit_desc", fallback: "Choose between file-transfer bytes per second or broadband bits per second."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("settings.unit_speed", fallback: "Network Speed Unit"))
        .navigationBarTitleDisplayMode(.inline)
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
