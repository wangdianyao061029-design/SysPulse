import SwiftUI

extension ThermalLevel {
    var tintColor: Color {
        switch self {
        case .nominal: return .green
        case .fair: return .yellow
        case .serious: return .orange
        case .critical: return .red
        }
    }
}

enum MetricTint {
    static func cpu(_ usage: Double) -> Color {
        switch usage {
        case ..<0.60: return .blue
        case ..<0.85: return .orange
        default: return .red
        }
    }

    static func memory(_ usage: Double) -> Color {
        switch usage {
        case ..<0.75: return .indigo
        case ..<0.90: return .orange
        default: return .red
        }
    }

    static func storage(_ usage: Double) -> Color {
        switch usage {
        case ..<0.80: return .cyan
        case ..<0.92: return .orange
        default: return .red
        }
    }

    static func core(_ kind: CoreKind) -> Color {
        switch kind {
        case .performance: return .indigo
        case .efficiency: return .teal
        case .standard: return .blue
        }
    }
}
