import SwiftUI

struct AboutView: View {
    @Bindable var engine: SystemTelemetryEngine
    @State private var showResetBanner = false
    @State private var resetHapticTrigger = 0

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.3.2"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "10"
        return "\(short) (\(build))"
    }

    var body: some View {
        let _ = engine.appLanguage

        NavigationStack {
            Form {
                // MARK: - Section 1: Customization (Language Picker)
                Section {
                    Picker(
                        L10n.tr("about.language", fallback: "Language"),
                        selection: $engine.appLanguage
                    ) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .pickerStyle(.navigationLink)
                } header: {
                    Text(L10n.tr("about.section.customization", fallback: "Customization"))
                } footer: {
                    Text(L10n.tr("about.language_desc", fallback: "Switch display language immediately without restarting the app."))
                }

                // MARK: - Section 2: Application (Version, Session Data, Compliance & Privacy Policy)
                Section {
                    LabeledContent(L10n.tr("about.current_version", fallback: "Current Version")) {
                        Text(appVersion)
                            .monospacedDigit()
                    }

                    LabeledContent(
                        L10n.tr("settings.build_mode", fallback: "Build Mode"),
                        value: AppGroupConfig.isSideloadBuild
                            ? L10n.tr("settings.build_sideload", fallback: "Sideload (Free Apple ID Ready)")
                            : L10n.tr("settings.build_appstore", fallback: "App Store (WidgetKit & App Group)")
                    )

                    Button(role: .destructive) {
                        engine.resetSessionMetrics()
                        showResetBanner = true
                        resetHapticTrigger += 1
                    } label: {
                        Label(
                            L10n.tr("settings.reset_peaks", fallback: "Reset Session Peaks & Today Traffic"),
                            systemImage: "arrow.counterclockwise"
                        )
                    }
                    .sensoryFeedback(.success, trigger: resetHapticTrigger)

                    if showResetBanner {
                        Text(L10n.tr("settings.reset_confirm", fallback: "Session peaks and today's traffic counters have been reset."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Label(
                            L10n.tr("settings.privacy_title", fallback: "Zero Data Collection"),
                            systemImage: "checkmark.shield.fill"
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.green)

                        Text(L10n.tr("settings.privacy_desc", fallback: "All telemetry is computed locally on-device using public iOS APIs. Nothing leaves your iPhone."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)

                    NavigationLink {
                        PrivacyPolicyView(engine: engine)
                    } label: {
                        Label(
                            L10n.tr("about.privacy_policy", fallback: "Privacy Policy"),
                            systemImage: "hand.raised"
                        )
                    }
                } header: {
                    Text(L10n.tr("about.section.application", fallback: "Application"))
                }
            }
            .navigationTitle(L10n.tr("about.title", fallback: "About"))
        }
    }
}

// MARK: - Native Privacy Policy Page

struct PrivacyPolicyView: View {
    let engine: SystemTelemetryEngine

    var body: some View {
        let _ = engine.appLanguage

        List {
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("app.name", fallback: "SysPulse"))
                            .font(.headline)
                        Text(L10n.tr("privacy.updated", fallback: "Effective: 2026 · 100% On-Device"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "hand.raised.fill")
                        .foregroundStyle(.green)
                }
            }

            Section(L10n.tr("privacy.sec1.title", fallback: "1. Zero Data Collection")) {
                Text(L10n.tr("privacy.sec1.body", fallback: "SysPulse does not collect, track, log, transmit, or share any personal data."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section(L10n.tr("privacy.sec2.title", fallback: "2. On-Device Hardware Telemetry")) {
                Text(L10n.tr("privacy.sec2.body", fallback: "All hardware metrics are computed strictly on-device using Apple's public APIs."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section(L10n.tr("privacy.sec3.title", fallback: "3. Permissions & Local Preferences")) {
                Text(L10n.tr("privacy.sec3.body", fallback: "SysPulse requires zero sensitive permissions and stores preferences only locally."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(L10n.tr("privacy.title", fallback: "Privacy Policy"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
