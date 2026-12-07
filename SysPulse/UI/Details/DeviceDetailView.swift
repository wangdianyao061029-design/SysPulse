import SwiftUI

struct DeviceDetailView: View {
    let engine: SystemTelemetryEngine
    let floatingManager: FloatingWindowManager

    var body: some View {
        let _ = engine.appLanguage
        let info = engine.device
        let spec = info.spec

        List {
            // Chip Specifications Section
            Section {
                LabeledContent(L10n.tr("device.chip_name", fallback: "Chip (SoC)"), value: spec.chipName)
                LabeledContent(L10n.tr("device.process_node", fallback: "Process Node"), value: spec.processNode)
                LabeledContent(L10n.tr("device.architecture", fallback: "Architecture"), value: spec.architecture)
                LabeledContent(L10n.tr("device.cpu_spec", fallback: "CPU Cores"), value: spec.cpuSummary)
                LabeledContent(L10n.tr("device.gpu_spec", fallback: "GPU"), value: spec.gpuSummary)
                LabeledContent(L10n.tr("device.neural_engine", fallback: "Neural Engine"), value: spec.neuralEngine)
                LabeledContent(L10n.tr("device.ram_spec", fallback: "Memory Spec"), value: spec.ramSpec)
                if let year = spec.releaseYear {
                    LabeledContent(L10n.tr("device.release_year", fallback: "Release Year")) {
                        Text(verbatim: String(year))
                            .monospacedDigit()
                    }
                }
            } header: {
                Text(L10n.tr("device.chip_section", fallback: "Chip Specifications"))
            } footer: {
                Text(
                    info.isDatabaseMatched
                        ? L10n.tr("device.database_matched", fallback: "Matched in built-in Apple Silicon database")
                        : L10n.tr("device.database_fallback", fallback: "Dynamic hardware detection (unlisted model fallback)")
                )
            }

            // Device & System Section
            Section(L10n.tr("device.system_section", fallback: "Device & System")) {
                LabeledContent(L10n.tr("device.model", fallback: "Device Model"), value: info.marketingName)
                LabeledContent(L10n.tr("device.identifier", fallback: "Model Identifier")) {
                    Text(info.identifier)
                        .monospacedDigit()
                }
                LabeledContent(L10n.tr("device.os_version", fallback: "System Version")) {
                    Text("\(info.osName) \(info.osVersion)")
                        .monospacedDigit()
                }
                if !info.osBuild.isEmpty {
                    LabeledContent(L10n.tr("device.os_build", fallback: "Build Number")) {
                        Text(info.osBuild)
                            .monospacedDigit()
                    }
                }
            }

            // Uptime & Boot Section
            Section(L10n.tr("device.uptime_section", fallback: "Uptime & Boot")) {
                LabeledContent(L10n.tr("device.uptime", fallback: "Uptime")) {
                    Text(MetricFormatters.uptime(info.uptime))
                        .monospacedDigit()
                }
                LabeledContent(L10n.tr("device.boot_time", fallback: "Last Boot")) {
                    Text(MetricFormatters.bootDate(info.bootDate))
                        .monospacedDigit()
                }
            }

            ModuleFloatingWindowSection(
                mode: .device,
                engine: engine,
                floatingManager: floatingManager
            )
        }
        .navigationTitle(L10n.tr("device.title", fallback: "Device & Chip"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
