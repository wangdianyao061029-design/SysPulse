import SwiftUI

/// Pure system-native floating menu (zero surrounding popover frame) with two secondary submenus:
/// Refresh Interval and Network Speed Unit.
struct QuickSettingsMenu: View {
    @Bindable var engine: SystemTelemetryEngine

    var body: some View {
        let _ = engine.appLanguage

        Menu {
            Menu {
                Picker(
                    L10n.tr("settings.interval", fallback: "Refresh Interval"),
                    selection: $engine.refreshInterval
                ) {
                    ForEach(RefreshIntervalOption.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                Text(L10n.tr("settings.interval", fallback: "Refresh Interval"))
                Text(engine.refreshInterval.label)
                Image(systemName: "timer")
            }

            Menu {
                Picker(
                    L10n.tr("settings.unit_speed", fallback: "Network Speed Unit"),
                    selection: $engine.speedUnit
                ) {
                    ForEach(SpeedUnitPreference.allCases) { unit in
                        Text(unit.title).tag(unit)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                Text(L10n.tr("settings.unit_speed", fallback: "Network Speed Unit"))
                Text(engine.speedUnit.title)
                Image(systemName: "speedometer")
            }
        } label: {
            Image(systemName: "gearshape")
        }
        .accessibilityLabel(L10n.tr("quick_settings.title", fallback: "Quick Settings"))
    }
}
