import Foundation
#if canImport(WidgetKit) && !SIDELOAD_BUILD
import WidgetKit
#endif

enum AppGroupConfig {
    static let widgetKind = "SysPulseOverviewWidget"

    #if SIDELOAD_BUILD
    static let suiteName: String? = nil
    static let isSideloadBuild = true
    #else
    static let suiteName: String? = "group.com.syspulse.shared"
    static let isSideloadBuild = false
    #endif
}

/// Thread-safe persistence layer shared between main app and WidgetKit extension.
/// Automatically falls back to `UserDefaults.standard` when running in free-account sideload mode.
final class SharedSnapshotStore: @unchecked Sendable {
    static let shared = SharedSnapshotStore()

    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private enum Keys {
        static let widgetSnapshot = "syspulse.widget.snapshot.v1"
        static let todayTraffic = "syspulse.network.todayTraffic.v1"
        static let refreshInterval = "syspulse.settings.refreshInterval.v1"
        static let speedUnit = "syspulse.settings.speedUnit.v1"
        static let appLanguage = "syspulse.settings.appLanguage.v1"
        static let floatingMetrics = "syspulse.floating.metrics.v1"
    }

    init(suiteName: String? = AppGroupConfig.suiteName) {
        if let suiteName, let groupDefaults = UserDefaults(suiteName: suiteName) {
            self.defaults = groupDefaults
        } else {
            self.defaults = .standard
        }
    }

    // MARK: - Widget Snapshot

    func saveSnapshot(_ snapshot: WidgetSnapshot, reloadWidget: Bool = false) {
        if let data = try? encoder.encode(snapshot) {
            defaults.set(data, forKey: Keys.widgetSnapshot)
        }
        if reloadWidget {
            reloadWidgets()
        }
    }

    func loadSnapshot() -> WidgetSnapshot? {
        guard let data = defaults.data(forKey: Keys.widgetSnapshot) else {
            return nil
        }
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    func reloadWidgets() {
        #if canImport(WidgetKit) && !SIDELOAD_BUILD
        WidgetCenter.shared.reloadTimelines(ofKind: AppGroupConfig.widgetKind)
        #endif
    }

    // MARK: - Today's Traffic

    func loadTodayTraffic(for date: Date = Date()) -> TodayTrafficRecord {
        let key = dayKey(for: date)
        if let data = defaults.data(forKey: Keys.todayTraffic),
           let record = try? decoder.decode(TodayTrafficRecord.self, from: data),
           record.dayKey == key {
            return record
        }
        return TodayTrafficRecord(dayKey: key, downloadBytes: 0, uploadBytes: 0)
    }

    func saveTodayTraffic(_ record: TodayTrafficRecord) {
        if let data = try? encoder.encode(record) {
            defaults.set(data, forKey: Keys.todayTraffic)
        }
    }

    func resetTodayTraffic(for date: Date = Date()) {
        saveTodayTraffic(TodayTrafficRecord(dayKey: dayKey(for: date), downloadBytes: 0, uploadBytes: 0))
    }

    // MARK: - User Preferences

    func loadRefreshInterval() -> RefreshIntervalOption {
        let value = defaults.double(forKey: Keys.refreshInterval)
        return RefreshIntervalOption(rawValue: value) ?? .oneSecond
    }

    func saveRefreshInterval(_ interval: RefreshIntervalOption) {
        defaults.set(interval.rawValue, forKey: Keys.refreshInterval)
    }

    func loadSpeedUnit() -> SpeedUnitPreference {
        if let raw = defaults.string(forKey: Keys.speedUnit),
           let unit = SpeedUnitPreference(rawValue: raw) {
            return unit
        }
        return .bytesPerSecond
    }

    func saveSpeedUnit(_ unit: SpeedUnitPreference) {
        defaults.set(unit.rawValue, forKey: Keys.speedUnit)
    }

    func loadAppLanguage() -> AppLanguage {
        if let raw = defaults.string(forKey: Keys.appLanguage),
           let language = AppLanguage(rawValue: raw) {
            return language
        }
        return AppLanguage.systemDefault
    }

    func saveAppLanguage(_ language: AppLanguage) {
        defaults.set(language.rawValue, forKey: Keys.appLanguage)
    }

    func loadFloatingMetrics() -> [FloatingMetricItem] {
        guard let rawValues = defaults.stringArray(forKey: Keys.floatingMetrics) else {
            return FloatingMetricItem.defaultSelection
        }
        let ordered = FloatingMetricItem.allCases.filter { rawValues.contains($0.rawValue) }
        return ordered.isEmpty ? FloatingMetricItem.defaultSelection : ordered
    }

    func saveFloatingMetrics(_ items: [FloatingMetricItem]) {
        let sanitized = items.isEmpty ? FloatingMetricItem.defaultSelection : items
        let ordered = FloatingMetricItem.allCases.filter { sanitized.contains($0) }
        defaults.set(ordered.map(\.rawValue), forKey: Keys.floatingMetrics)
    }

    // MARK: - Helpers

    func dayKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
