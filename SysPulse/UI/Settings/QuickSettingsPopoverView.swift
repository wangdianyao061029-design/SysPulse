import SwiftUI

/// Pure system-native floating popover with secondary navigation menus for Refresh Interval and Speed Unit.
struct QuickSettingsPopoverView: View {
    @Bindable var engine: SystemTelemetryEngine

    var body: some View {
        let _ = engine.appLanguage

        NavigationStack {
            Form {
                Section {
                    Picker(
                        L10n.tr("settings.interval", fallback: "Refresh Interval"),
                        selection: $engine.refreshInterval
                    ) {
                        ForEach(RefreshIntervalOption.allCases) { option in
                            Text(option.label).tag(option)
                        }
                    }
                    .pickerStyle(.navigationLink)

                    Picker(
                        L10n.tr("settings.unit_speed", fallback: "Network Speed Unit"),
                        selection: $engine.speedUnit
                    ) {
                        ForEach(SpeedUnitPreference.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }
                    .pickerStyle(.navigationLink)
                }
            }
            .navigationTitle(L10n.tr("quick_settings.title", fallback: "Quick Settings"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .frame(width: 310, height: 250)
    }
}
