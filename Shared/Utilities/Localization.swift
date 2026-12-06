import Foundation
import os

private final class SharedBundleToken {}

enum L10n {
    private static let languageLock = OSAllocatedUnfairLock<AppLanguage?>(initialState: nil)

    static var bundle: Bundle {
        Bundle(for: SharedBundleToken.self)
    }

    static func setLanguage(_ language: AppLanguage) {
        languageLock.withLock { $0 = language }
    }

    static var activeLanguage: AppLanguage {
        if let override = languageLock.withLock({ $0 }) {
            return override
        }
        return SharedSnapshotStore.shared.loadAppLanguage()
    }

    static var currentLocale: Locale {
        activeLanguage.locale
    }

    private static func resolvedBundle() -> Bundle {
        let code = activeLanguage.rawValue
        for candidate in [bundle, Bundle.main] {
            if let path = candidate.path(forResource: code, ofType: "lproj"),
               let langBundle = Bundle(path: path) {
                return langBundle
            }
        }
        return bundle
    }

    static func tr(_ key: String, fallback: String) -> String {
        let targetBundle = resolvedBundle()
        let localized = targetBundle.localizedString(forKey: key, value: fallback, table: "Localizable")
        if localized == key && targetBundle != .main {
            return Bundle.main.localizedString(forKey: key, value: fallback, table: "Localizable")
        }
        return localized
    }

    static func format(_ key: String, fallback: String, _ args: CVarArg...) -> String {
        let pattern = tr(key, fallback: fallback)
        return String(format: pattern, locale: currentLocale, arguments: args)
    }
}
