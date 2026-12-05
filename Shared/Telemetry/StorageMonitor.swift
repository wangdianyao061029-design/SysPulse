import Foundation

/// Public-API local storage monitor aligned with iOS Settings capacity calculation.
enum StorageMonitor {
    static func sample() -> StorageMetrics {
        let homeURL = URL(fileURLWithPath: NSHomeDirectory())
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]

        guard let values = try? homeURL.resourceValues(forKeys: keys) else {
            return .empty
        }

        let total = UInt64(max(0, values.volumeTotalCapacity ?? 0))
        let availableImmediate = UInt64(max(0, values.volumeAvailableCapacity ?? 0))
        let availableImportant: UInt64
        if let important = values.volumeAvailableCapacityForImportantUsage, important >= 0 {
            availableImportant = UInt64(important)
        } else {
            availableImportant = availableImmediate
        }

        let clampedImportant = min(total, availableImportant)
        let clampedImmediate = min(clampedImportant, availableImmediate)
        let purgeable = clampedImportant > clampedImmediate ? (clampedImportant - clampedImmediate) : 0
        let used = total > clampedImportant ? (total - clampedImportant) : 0

        return StorageMetrics(
            totalBytes: total,
            usedBytes: used,
            availableImportantBytes: clampedImportant,
            availableImmediateBytes: clampedImmediate,
            purgeableBytes: purgeable
        )
    }
}
