import SwiftUI

struct ThermalDetailView: View {
    let engine: SystemTelemetryEngine
    let floatingManager: FloatingWindowManager

    var body: some View {
        let _ = engine.appLanguage
        let current = engine.thermalLevel

        List {
            // Current Thermal State Section
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Label {
                        Text(current.title)
                            .font(.title3.weight(.semibold))
                    } icon: {
                        Image(systemName: current.symbolName)
                            .foregroundStyle(current.tintColor)
                    }

                    Gauge(value: Double(current.rawValue + 1), in: 0...4) {
                        EmptyView()
                    }
                    .gaugeStyle(.accessoryLinearCapacity)
                    .tint(current.tintColor)

                    Text(current.explanation)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            // 4-Level Scale Reference Section
            Section {
                ForEach(ThermalLevel.allCases) { level in
                    let isCurrent = level == current
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: level.symbolName)
                            .foregroundStyle(level.tintColor)
                            .frame(width: 22)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(level.title)
                                .font(isCurrent ? .headline : .body)
                            Text(level.explanation)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer(minLength: 8)

                        if isCurrent {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.tint)
                        }
                    }
                    .padding(.vertical, 2)
                }
            } header: {
                Text(L10n.tr("thermal.scale_header", fallback: "Thermal Levels"))
            } footer: {
                Text(L10n.tr("thermal.note_api", fallback: "Uses Apple's official ProcessInfo.thermalState API (App Store compliant)."))
            }

            // Session Thermal Log Section
            Section("\(L10n.tr("thermal.log_header", fallback: "Session Thermal Log")) (\(engine.thermalEvents.count))") {
                ForEach(engine.thermalEvents) { event in
                    LabeledContent {
                        Text(MetricFormatters.timeOfDay(event.timestamp))
                            .monospacedDigit()
                    } label: {
                        Label {
                            Text(event.level.title)
                        } icon: {
                            Image(systemName: "circle.fill")
                                .imageScale(.small)
                                .foregroundStyle(event.level.tintColor)
                        }
                    }
                }
            }

            ModuleFloatingWindowSection(
                mode: .thermal,
                engine: engine,
                floatingManager: floatingManager
            )
        }
        .navigationTitle(L10n.tr("thermal.title", fallback: "Thermal State"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
