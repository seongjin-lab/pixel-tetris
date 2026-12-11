import Foundation

/// The system chooses the app language from its packaged .lproj resources.
enum L10n {
    static func home(_ key: String, _ arguments: CVarArg...) -> String {
        lookup(key, table: "Home", arguments: arguments)
    }

    static func game(_ key: String, _ arguments: CVarArg...) -> String {
        lookup(key, table: "Game", arguments: arguments)
    }

    static func content(_ key: String, _ arguments: CVarArg...) -> String {
        lookup(key, table: "Content", arguments: arguments)
    }

    static func lookup(_ key: String, table: String, arguments: [CVarArg] = [],
                       bundle: Bundle = .main) -> String {
        let template = bundle.localizedString(forKey: key, value: key, table: table)
        guard !arguments.isEmpty else { return template }
        return String(format: template, locale: Locale.current, arguments: arguments)
    }
}
