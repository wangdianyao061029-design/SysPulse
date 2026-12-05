import Foundation

/// Public-API thermal state reader wrapping `ProcessInfo.processInfo.thermalState`.
enum ThermalMonitor {
    static func currentLevel() -> ThermalLevel {
        ThermalLevel(state: ProcessInfo.processInfo.thermalState)
    }
}
