import SwiftUI

/// Pure system-native floating popover anchored to the Home dashboard toolbar button.
struct QuickSettingsPopoverView: View {
    @Bindable var engine: SystemTelemetryEngine

    var body: some View {
        let _ = engine.appLanguage

        NavigationStack {
            Form {
                Section(L10n.tr("settings.interval", fallback: "Refresh Interval")) {
                    Picker(
                        L10n.tr("settings.interval", fallback: "Refresh Interval"),
                        selection: $engine.refreshInterval
                    ) {
                        ForEach(RefreshIntervalOption.allCases) { option in
                            Text(option.label).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                Section(L10n.tr("settings.unit_speed", fallback: "Network Speed Unit")) {
                    Picker(
                        L10n.tr("settings.unit_speed", fallback: "Network Speed Unit"),
                        selection: $engine.speedUnit
                    ) {
                        ForEach(SpeedUnitPreference.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            }
            .navigationTitle(L10n.tr("quick_settings.title", fallback: "Quick Settings"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .frame(width: 310, height: 300)
    }
}
