import SwiftUI

struct SettingsView: View {
    @Bindable var engine: SystemTelemetryEngine
    @Environment(\.dismiss) private var dismiss
    @State private var showResetBanner = false

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("settings.sampling_section", fallback: "Sampling & Display")) {
                    Picker(L10n.tr("settings.interval", fallback: "Refresh Interval"), selection: $engine.refreshInterval) {
                        ForEach(RefreshIntervalOption.allCases) { option in
                            Text(option.label).tag(option)
                        }
                    }

                    Picker(L10n.tr("settings.unit_speed", fallback: "Network Speed Unit"), selection: $engine.speedUnit) {
                        ForEach(SpeedUnitPreference.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }
                }

                Section(L10n.tr("settings.session_section", fallback: "Session Data")) {
                    Button(role: .destructive) {
                        engine.resetSessionMetrics()
                        showResetBanner = true
                    } label: {
                        Label(
                            L10n.tr("settings.reset_peaks", fallback: "Reset Session Peaks & Today Traffic"),
                            systemImage: "arrow.counterclockwise"
                        )
                    }

                    if showResetBanner {
                        Text(L10n.tr("settings.reset_confirm", fallback: "Session peaks and today's traffic counters have been reset."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section(L10n.tr("settings.about_section", fallback: "About & Compliance")) {
                    HStack {
                        Text(L10n.tr("settings.build_mode", fallback: "Build Mode"))
                        Spacer()
                        Text(
                            AppGroupConfig.isSideloadBuild
                                ? L10n.tr("settings.build_sideload", fallback: "Sideload (Free Apple ID Ready)")
                                : L10n.tr("settings.build_appstore", fallback: "App Store (WidgetKit & App Group)")
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                    }

                    HStack {
                        Text(L10n.tr("settings.version", fallback: "App Version"))
                        Spacer()
                        Text(appVersion)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Label(L10n.tr("settings.privacy_title", fallback: "Zero Data Collection"), systemImage: "lock.shield.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.green)
                        Text(L10n.tr("settings.privacy_desc", fallback: "All telemetry is computed locally on-device using public iOS APIs. Nothing leaves your iPhone."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(L10n.tr("settings.title", fallback: "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("common.done", fallback: "Done")) {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
