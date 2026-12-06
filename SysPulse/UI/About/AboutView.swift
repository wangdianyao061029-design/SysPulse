import SwiftUI

struct AboutView: View {
    @Bindable var engine: SystemTelemetryEngine
    @State private var showResetBanner = false

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        let _ = engine.appLanguage

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // MARK: - Section 1: Customization
                    DashboardSectionHeader(title: L10n.tr("about.section.customization", fallback: "Customization"))

                    AppleCard {
                        VStack(alignment: .leading, spacing: 10) {
                            CardHeaderView(
                                icon: "globe",
                                iconColor: .blue,
                                title: L10n.tr("about.section.customization", fallback: "Customization"),
                                showChevron: false
                            )

                            Divider()

                            NavigationLink {
                                LanguagePickerView(engine: engine)
                            } label: {
                                AboutNavRow(
                                    label: L10n.tr("about.language", fallback: "Language"),
                                    value: engine.appLanguage.displayName
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // MARK: - Section 2: Application
                    DashboardSectionHeader(title: L10n.tr("about.section.application", fallback: "Application"))

                    // App Version & Build Mode Card
                    AppleCard {
                        VStack(alignment: .leading, spacing: 10) {
                            CardHeaderView(
                                icon: "app.badge",
                                iconColor: .indigo,
                                title: L10n.tr("about.app_info_card", fallback: "App Info"),
                                showChevron: false
                            )

                            Divider()

                            KeyValueRow(
                                label: L10n.tr("about.current_version", fallback: "Current Version"),
                                value: appVersion
                            )

                            KeyValueRow(
                                label: L10n.tr("settings.build_mode", fallback: "Build Mode"),
                                value: AppGroupConfig.isSideloadBuild
                                    ? L10n.tr("settings.build_sideload", fallback: "Sideload (Free Apple ID Ready)")
                                    : L10n.tr("settings.build_appstore", fallback: "App Store (WidgetKit & App Group)"),
                                isMonospaced: false
                            )
                        }
                    }

                    // Session Data Card (under Application)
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

                    // About & Privacy Compliance Card (with Privacy Policy drill-down, under Application)
                    AppleCard {
                        VStack(alignment: .leading, spacing: 10) {
                            CardHeaderView(
                                icon: "lock.shield.fill",
                                iconColor: .green,
                                title: L10n.tr("settings.about_section", fallback: "About & Compliance"),
                                showChevron: false
                            )

                            Divider()

                            VStack(alignment: .leading, spacing: 4) {
                                Label(
                                    L10n.tr("settings.privacy_title", fallback: "Zero Data Collection"),
                                    systemImage: "checkmark.shield.fill"
                                )
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.green)

                                Text(L10n.tr("settings.privacy_desc", fallback: "All telemetry is computed locally on-device using public iOS APIs. Nothing leaves your iPhone."))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)

                            Divider()

                            NavigationLink {
                                PrivacyPolicyView(engine: engine)
                            } label: {
                                AboutNavRow(
                                    label: L10n.tr("about.privacy_policy", fallback: "Privacy Policy"),
                                    value: ""
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L10n.tr("about.title", fallback: "About"))
            .navigationBarTitleDisplayMode(.large)
        }
    }
}

// MARK: - Navigation Row

private struct AboutNavRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.primary)

            Spacer(minLength: 8)

            if !value.isEmpty {
                Text(value)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
    }
}

// MARK: - Language Picker Subpage

struct LanguagePickerView: View {
    @Bindable var engine: SystemTelemetryEngine

    var body: some View {
        let _ = engine.appLanguage

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                AppleCard {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(AppLanguage.allCases.enumerated()), id: \.element.id) { index, language in
                            if index > 0 {
                                Divider()
                                    .padding(.vertical, 6)
                            }
                            Button {
                                engine.appLanguage = language
                            } label: {
                                HStack(spacing: 12) {
                                    Text(language.displayName)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    if engine.appLanguage == language {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(.blue)
                                    }
                                }
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Text(L10n.tr("about.language_desc", fallback: "Switch display language immediately without restarting the app."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("about.language", fallback: "Language"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Built-in Privacy Policy Page

struct PrivacyPolicyView: View {
    let engine: SystemTelemetryEngine

    var body: some View {
        let _ = engine.appLanguage

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                AppleCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Image(systemName: "hand.raised.fill")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(.green)
                                .frame(width: 38, height: 38)
                                .background(Color.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.tr("app.name", fallback: "SysPulse"))
                                    .font(.headline)
                                Text(L10n.tr("privacy.updated", fallback: "Effective: 2026 · 100% On-Device"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                PrivacyPolicySectionCard(
                    title: L10n.tr("privacy.sec1.title", fallback: "1. Zero Data Collection"),
                    content: L10n.tr("privacy.sec1.body", fallback: "SysPulse does not collect, track, log, transmit, or share any personal data.")
                )

                PrivacyPolicySectionCard(
                    title: L10n.tr("privacy.sec2.title", fallback: "2. On-Device Hardware Telemetry"),
                    content: L10n.tr("privacy.sec2.body", fallback: "All hardware metrics are computed strictly on-device using Apple's public APIs.")
                )

                PrivacyPolicySectionCard(
                    title: L10n.tr("privacy.sec3.title", fallback: "3. Permissions & Local Preferences"),
                    content: L10n.tr("privacy.sec3.body", fallback: "SysPulse requires zero sensitive permissions and stores preferences only locally.")
                )
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("privacy.title", fallback: "Privacy Policy"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct PrivacyPolicySectionCard: View {
    let title: String
    let content: String

    var body: some View {
        AppleCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Text(content)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
