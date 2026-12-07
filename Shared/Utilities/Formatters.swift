import Foundation

enum MetricFormatters {
    /// Formats memory/RAM sizes using binary units (1024-based: MiB/GiB displayed as MB/GB).
    static func memory(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .memory
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter.string(fromByteCount: Int64(clamping: bytes))
    }

    /// Formats memory/RAM size strictly in binary gigabytes with 2 decimal places (e.g. "1.52 GB").
    static func memoryGB(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824.0
        return String(format: "%.2f GB", gb)
    }

    /// Formats disk storage sizes using decimal units (1000-based, matching iOS Settings).
    static func storage(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB, .useTB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter.string(fromByteCount: Int64(clamping: bytes))
    }

    /// Formats cumulative network transfer volumes.
    static func dataVolume(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter.string(fromByteCount: Int64(clamping: bytes))
    }

    /// Formats instantaneous network speed in Bytes/s or Bits/s.
    static func speed(_ bytesPerSecond: Double, unit: SpeedUnitPreference) -> String {
        let clamped = max(0, bytesPerSecond)
        switch unit {
        case .bytesPerSecond:
            if clamped < 1024 {
                return String(format: "%.0f B/s", clamped)
            } else if clamped < 1024 * 1024 {
                return String(format: "%.1f KB/s", clamped / 1024.0)
            } else if clamped < 1024 * 1024 * 1024 {
                return String(format: "%.2f MB/s", clamped / (1024.0 * 1024.0))
            } else {
                return String(format: "%.2f GB/s", clamped / (1024.0 * 1024.0 * 1024.0))
            }
        case .bitsPerSecond:
            let bits = clamped * 8.0
            if bits < 1000 {
                return String(format: "%.0f bps", bits)
            } else if bits < 1_000_000 {
                return String(format: "%.1f Kbps", bits / 1000.0)
            } else if bits < 1_000_000_000 {
                return String(format: "%.2f Mbps", bits / 1_000_000.0)
            } else {
                return String(format: "%.2f Gbps", bits / 1_000_000_000.0)
            }
        }
    }

    /// Formats percentage ratio (0.0...1.0) into string like "42.5%" or "43%".
    static func percent(_ ratio: Double, decimals: Int = 1) -> String {
        let pct = min(max(ratio, 0), 1) * 100.0
        return String(format: "%.\(decimals)f%%", pct)
    }

    /// Formats system uptime duration in a compact, localized representation.
    static func uptime(_ interval: TimeInterval) -> String {
        let totalSeconds = max(0, Int(interval))
        let days = totalSeconds / 86_400
        let hours = (totalSeconds % 86_400) / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60

        let d = L10n.tr("uptime.days_short", fallback: "d")
        let h = L10n.tr("uptime.hours_short", fallback: "h")
        let m = L10n.tr("uptime.minutes_short", fallback: "m")
        let s = L10n.tr("uptime.seconds_short", fallback: "s")

        if days > 0 {
            return "\(days)\(d) \(hours)\(h) \(minutes)\(m)"
        } else if hours > 0 {
            return "\(hours)\(h) \(minutes)\(m) \(seconds)\(s)"
        } else {
            return "\(minutes)\(m) \(seconds)\(s)"
        }
    }

    /// Formats an absolute timestamp (e.g. boot date).
    static func bootDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = L10n.currentLocale
        return formatter.string(from: date)
    }

    /// Formats a short clock time (HH:mm:ss).
    static func timeOfDay(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}
