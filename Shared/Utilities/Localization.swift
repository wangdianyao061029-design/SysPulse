import Foundation

private final class SharedBundleToken {}

enum L10n {
    static var bundle: Bundle {
        Bundle(for: SharedBundleToken.self)
    }

    static func tr(_ key: String, fallback: String) -> String {
        let localized = NSLocalizedString(key, tableName: "Localizable", bundle: bundle, value: fallback, comment: "")
        if localized == key && bundle != .main {
            return NSLocalizedString(key, tableName: "Localizable", bundle: .main, value: fallback, comment: "")
        }
        return localized
    }

    static func format(_ key: String, fallback: String, _ args: CVarArg...) -> String {
        let pattern = tr(key, fallback: fallback)
        return String(format: pattern, locale: Locale.current, arguments: args)
    }
}
