import SwiftUI

struct DeviceDetailView: View {
    let engine: SystemTelemetryEngine

    var body: some View {
        let info = engine.device
        let spec = info.spec

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Chip Specifications Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeaderView(
                            icon: "cpu.fill",
                            iconColor: .purple,
                            title: L10n.tr("device.chip_section", fallback: "Chip Specifications"),
                            showChevron: false
                        )

                        Divider()

                        KeyValueRow(
                            label: L10n.tr("device.chip_name", fallback: "Chip (SoC)"),
                            value: spec.chipName,
                            isMonospaced: false
                        )
                        KeyValueRow(
                            label: L10n.tr("device.process_node", fallback: "Process Node"),
                            value: spec.processNode,
                            isMonospaced: false
                        )
                        KeyValueRow(
                            label: L10n.tr("device.architecture", fallback: "Architecture"),
                            value: spec.architecture,
                            isMonospaced: false
                        )
                        KeyValueRow(
                            label: L10n.tr("device.cpu_spec", fallback: "CPU Cores"),
                            value: spec.cpuSummary,
                            isMonospaced: false
                        )
                        KeyValueRow(
                            label: L10n.tr("device.gpu_spec", fallback: "GPU"),
                            value: spec.gpuSummary,
                            isMonospaced: false
                        )
                        KeyValueRow(
                            label: L10n.tr("device.neural_engine", fallback: "Neural Engine"),
                            value: spec.neuralEngine,
                            isMonospaced: false
                        )
                        KeyValueRow(
                            label: L10n.tr("device.ram_spec", fallback: "Memory Spec"),
                            value: spec.ramSpec,
                            isMonospaced: false
                        )
                        if let year = spec.releaseYear {
                            KeyValueRow(
                                label: L10n.tr("device.release_year", fallback: "Release Year"),
                                value: "\(year)"
                            )
                        }

                        Label(
                            info.isDatabaseMatched
                                ? L10n.tr("device.database_matched", fallback: "Matched in built-in Apple Silicon database")
                                : L10n.tr("device.database_fallback", fallback: "Dynamic hardware detection (unlisted model fallback)"),
                            systemImage: info.isDatabaseMatched ? "checkmark.seal.fill" : "sparkles"
                        )
                        .font(.caption2)
                        .foregroundStyle(info.isDatabaseMatched ? .green : .secondary)
                        .padding(.top, 4)
                    }
                }

                // Device & OS Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeaderView(
                            icon: info.identifier.hasPrefix("iPad") ? "ipad" : "iphone",
                            iconColor: .blue,
                            title: L10n.tr("device.system_section", fallback: "Device & System"),
                            showChevron: false
                        )

                        Divider()

                        KeyValueRow(
                            label: L10n.tr("device.model", fallback: "Device Model"),
                            value: info.marketingName,
                            isMonospaced: false
                        )
                        KeyValueRow(
                            label: L10n.tr("device.identifier", fallback: "Model Identifier"),
                            value: info.identifier
                        )
                        KeyValueRow(
                            label: L10n.tr("device.os_version", fallback: "System Version"),
                            value: "\(info.osName) \(info.osVersion)"
                        )
                        if !info.osBuild.isEmpty {
                            KeyValueRow(
                                label: L10n.tr("device.os_build", fallback: "Build Number"),
                                value: info.osBuild
                            )
                        }
                    }
                }

                // Uptime & Boot Card
                AppleCard {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeaderView(
                            icon: "clock.fill",
                            iconColor: .green,
                            title: L10n.tr("device.uptime_section", fallback: "Uptime & Boot"),
                            showChevron: false
                        )

                        Divider()

                        KeyValueRow(
                            label: L10n.tr("device.uptime", fallback: "Uptime"),
                            value: MetricFormatters.uptime(info.uptime)
                        )
                        KeyValueRow(
                            label: L10n.tr("device.boot_time", fallback: "Last Boot"),
                            value: MetricFormatters.bootDate(info.bootDate)
                        )
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L10n.tr("device.title", fallback: "Device & Chip"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
