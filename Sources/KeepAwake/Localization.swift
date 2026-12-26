import Foundation

enum AppLanguage: String, CaseIterable {
    case english = "en", simplified = "zh-Hans", traditional = "zh-Hant"
    case japanese = "ja", korean = "ko", german = "de", french = "fr", spanish = "es"

    static let preference = "appLanguage"
    static let automatic = "system"

    static func resolve(_ choice: String?, preferred: [String] = Locale.preferredLanguages) -> Self {
        if let choice, let language = Self(rawValue: choice) { return language }
        let codes = allCases.map(\.rawValue)
        let match = Bundle.preferredLocalizations(from: codes, forPreferences: preferred).first
        return Self(rawValue: match ?? "") ?? .english
    }

    private static let systemLanguage = resolve(automatic)

    static var current: Self {
        Self(rawValue: UserDefaults.standard.string(forKey: preference) ?? "") ?? systemLanguage
    }

    var locale: Locale { Locale(identifier: rawValue) }
    var name: String {
        switch self {
        case .english: "English"
        case .simplified: "简体中文"
        case .traditional: "繁體中文"
        case .japanese: "日本語"
        case .korean: "한국어"
        case .german: "Deutsch"
        case .french: "Français"
        case .spanish: "Español"
        }
    }

    /// Release bundles contain the same .lproj directories as the source tree.
    /// SwiftPM's test executable and swift run don't have an app bundle.
    private static let tables: [Self: [String: String]] = {
        let root: URL
        if Bundle.main.bundleURL.pathExtension == "app" {
            root = Bundle.main.resourceURL ?? Bundle.main.bundleURL
        } else {
            root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources")
        }
        return Dictionary(uniqueKeysWithValues: allCases.map { language in
            let url = root.appendingPathComponent(language.rawValue + ".lproj/Localizable.strings")
            let table = (try? Data(contentsOf: url)).flatMap {
                try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: String]
            }
            return (language, table ?? [:])
        })
    }()

    var strings: [String: String] { Self.tables[self] ?? [:] }

    func text(_ key: String, _ values: [String] = []) -> String {
        var result = strings[key] ?? Self.english.strings[key] ?? key
        for (index, value) in values.enumerated() {
            result = result.replacingOccurrences(of: "{\(index)}", with: value)
        }
        return result
    }

    func duration(_ seconds: Int) -> String {
        var calendar = Calendar.current
        calendar.locale = locale
        let formatter = DateComponentsFormatter()
        formatter.calendar = calendar
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = seconds >= 86400 ? [.day, .hour] :
            seconds >= 3600 ? [.hour, .minute] : [.minute, .second]
        formatter.zeroFormattingBehavior = .dropAll
        formatter.maximumUnitCount = 2
        return formatter.string(from: TimeInterval(max(0, seconds))) ?? String(seconds)
    }

    func date(_ date: Date, template: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    static func clock(_ date: Date, seconds: Bool = false) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = seconds ? "HH:mm:ss" : "HH:mm"
        return formatter.string(from: date)
    }
}

func tr(_ key: String, _ values: String...) -> String {
    AppLanguage.current.text(key, values)
}
