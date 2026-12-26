import Foundation
import Testing
@testable import AIAwakeLockscreen

struct LocalizationTests {
    @Test func languageFallbackAndOverride() {
        let choices: [(String, AppLanguage)] = [
            ("zh-CN", .simplified), ("zh-SG", .simplified), ("zh-HK", .traditional),
            ("zh-TW", .traditional), ("ja-JP", .japanese), ("ko-KR", .korean),
            ("de-AT", .german), ("es-MX", .spanish), ("fr-CA", .french), ("pt-BR", .english)
        ]
        for (identifier, language) in choices {
            #expect(AppLanguage.resolve("system", preferred: [identifier]) == language)
            #expect(AppLanguage.resolve("en", preferred: [identifier]) == .english)
        }
        #expect(AppLanguage.resolve("removed", preferred: ["da", "de-DE"]) == .german)
    }

    @Test func allCatalogsHaveMatchingKeysAndPlaceholders() throws {
        let english = AppLanguage.english.strings
        #expect(english.count >= 90)
        let expression = try NSRegularExpression(pattern: #"\{[0-9]+\}"#)
        func placeholders(_ s: String) -> [String] {
            expression.matches(in: s, range: NSRange(s.startIndex..., in: s)).map {
                (s as NSString).substring(with: $0.range)
            }.sorted()
        }
        for language in AppLanguage.allCases {
            let entries = language.strings
            #expect(Set(entries.keys) == Set(english.keys))
            for (key, value) in entries {
                #expect(!value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                #expect(placeholders(value) == placeholders(english[key] ?? ""))
            }
            let summary = language.text("lock.key", ["F16", language.duration(180)])
            #expect(summary.contains("F16") && summary.contains("3") && !summary.contains("{"))
        }
    }

    @Test func everySourceKeyHasATranslation() throws {
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources/AIAwakeLockscreen")
        let pattern = try NSRegularExpression(pattern: #"\btr\("([A-Za-z.]+)""#)
        var used = Set<String>()
        for url in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                used.insert((text as NSString).substring(with: match.range(at: 1)))
            }
        }
        #expect(Set(AppLanguage.english.strings.keys) == used)
    }

    @Test func clockAlwaysHasTwoMinuteDigits() throws {
        let date = try #require(Calendar.current.date(bySettingHour: 20, minute: 8, second: 3, of: Date()))
        #expect(AppLanguage.clock(date) == "20:08")
        #expect(AppLanguage.clock(date, seconds: true) == "20:08:03")
    }

    @Test @MainActor func firstLaunchDoesNotRequestOrCheckInputPermission() {
        let name = "AIAwakeLockscreen.fresh.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(false, forKey: "startOnLaunch")
        let fresh = AwakeController(defaults: defaults, checkInputPermission: {
            Issue.record("Checked input access without opt-in")
            return false
        })
        fresh.start()
        fresh.performNow()
        fresh.requestInputAccess()
        #expect(fresh.isRunning && !fresh.simulatesInput && fresh.actionCount == 0)
        #expect(fresh.intervalValue == 30 && fresh.onlyWhenIdle && fresh.functionKey == .f16)
        fresh.stop()
    }

    @Test @MainActor func intervalAndLegacyPreferences() {
        let name = "AIAwakeLockscreen.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(false, forKey: "startOnLaunch")
        defaults.set(false, forKey: "simulatesInput")
        defaults.set(180, forKey: "intervalValue")
        let disabled = AwakeController(defaults: defaults, checkInputPermission: { true })
        disabled.start()
        #expect(!disabled.simulatesInput && disabled.isRunning && disabled.nextActionAt == nil)
        disabled.stop()
        defaults.removeObject(forKey: "simulatesInput")
        let legacy = AwakeController(defaults: defaults, checkInputPermission: { false })
        #expect(legacy.simulatesInput && legacy.intervalSeconds == 180)
        #expect(AwakeController.validInterval(Int.max, in: .minutes) == 999)
        #expect(AwakeController.validInterval(0, in: .minutes) == 1)
        #expect(AwakeController.validInterval(-2, in: .seconds) == 5)
        legacy.intervalUnit = .minutes
        legacy.intervalValue = 1
        legacy.intervalUnit = .seconds
        #expect(legacy.intervalValue == 5 && legacy.intervalSeconds == 5)
    }
}
