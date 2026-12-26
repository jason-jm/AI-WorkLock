import AppKit
import Testing
@testable import AIAwakeLockscreen

struct SleepRuleTests {
    private var calendar: Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return result
    }

    private func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func countdownIncludesCurrentSecondsAndRejectsInvalidInput() {
        let now = date(12, 13, 23, 59).addingTimeInterval(13)
        let plan = SleepRule.countdown(minutes: "1", from: now)
        #expect(plan?.nextDate(after: now) == date(12, 14, 0, 0).addingTimeInterval(13))
        for invalid in ["", "0", "-3", "1.1", "10081", "9999999999999999999999999999999999"] {
            #expect(SleepRule.countdown(minutes: invalid, from: now) == nil)
        }
    }

    @Test func dayBoundary() {
        let rule = SleepRule.daily(hour: 0, minute: 0)
        let today = date(12, 13, 0, 0)
        #expect(rule.nextDate(after: today.addingTimeInterval(-1), calendar: calendar) == today)
        #expect(rule.nextDate(after: today, calendar: calendar) == date(12, 14, 0, 0))
        #expect(SleepRule.once(today).nextDate(after: today, calendar: calendar) == nil)
        #expect(SleepRule.daily(hour: 25, minute: 0).nextDate(after: today) == nil)
    }

    @Test func followsLocalTimeAcrossDaylightSaving() {
        let rule = SleepRule.daily(hour: 2, minute: 30)
        let skipped = rule.nextDate(after: date(3, 7, 12, 0), calendar: calendar)
        #expect(skipped == date(3, 8, 3, 0))
        #expect(rule.nextDate(after: date(3, 8, 3, 0), calendar: calendar) == date(3, 9, 2, 30))
        let repeated = SleepRule.daily(hour: 1, minute: 30)
        let first = repeated.nextDate(after: date(11, 1, 0, 0), calendar: calendar)!
        #expect(repeated.nextDate(after: first, calendar: calendar) == date(11, 2, 1, 30))
    }
}

@MainActor
struct SleepSchedulerTests {
    private final class Recorder {
        var events: [String] = []
    }

    private func withDefaults(_ body: (UserDefaults) throws -> Void) rethrows {
        let name = "AIAwakeLockscreen.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        try body(defaults)
    }

    private func scheduler(_ defaults: UserDefaults, _ recorder: Recorder, fail: Bool = false) -> SleepScheduler {
        SleepScheduler(defaults: defaults, stopKeepingAwake: {
            recorder.events.append("stop")
        }, requestSleep: {
            recorder.events.append("sleep")
            if fail { throw SystemSleep.Failure.unavailable }
        })
    }

    @Test func stopsFirstAndFiresOnlyOnce() {
        withDefaults { defaults in
            let recorder = Recorder()
            let sleep = scheduler(defaults, recorder)
            let date = Date().addingTimeInterval(600)
            #expect(sleep.schedule(.once(date)))
            sleep.checkDeadline(at: date.addingTimeInterval(-1))
            #expect(recorder.events.isEmpty)
            sleep.checkDeadline(at: date)
            sleep.checkDeadline(at: date.addingTimeInterval(1))
            #expect(recorder.events == ["stop", "sleep"])
            #expect(sleep.scheduled == nil)
            #expect(scheduler(defaults, recorder).scheduled == nil)
        }
    }

    @Test func cancelReplaceAndRelaunch() {
        withDefaults { defaults in
            let recorder = Recorder()
            var sleep = scheduler(defaults, recorder)
            let first = Date().addingTimeInterval(60)
            let second = first.addingTimeInterval(600)
            #expect(sleep.schedule(.once(first)))
            #expect(sleep.schedule(.once(second)))
            #expect(!sleep.schedule(.once(.distantPast)))
            sleep.checkDeadline(at: first)
            #expect(recorder.events.isEmpty)
            sleep = scheduler(defaults, recorder)
            #expect(sleep.scheduled?.date == second)
            sleep.cancel()
            sleep.checkDeadline(at: second)
            #expect(recorder.events.isEmpty)
            #expect(scheduler(defaults, recorder).scheduled == nil)
        }
    }

    @Test func advancesDailyEvenIfSystemRefuses() {
        withDefaults { defaults in
            let recorder = Recorder()
            let sleep = scheduler(defaults, recorder, fail: true)
            #expect(sleep.schedule(.daily(hour: 23, minute: 30)))
            let first = sleep.scheduled!.date
            sleep.checkDeadline(at: first)
            #expect(sleep.message != nil)
            #expect(sleep.scheduled!.date > first)
            sleep.checkDeadline(at: first.addingTimeInterval(1))
            #expect(recorder.events == ["stop", "sleep"])
        }
    }

    @Test func skipsStaleAndExpiredPlans() throws {
        try withDefaults { defaults in
            let recorder = Recorder()
            let sleep = scheduler(defaults, recorder)
            let date = Date().addingTimeInterval(600)
            #expect(sleep.schedule(.once(date)))
            sleep.checkDeadline(at: date.addingTimeInterval(90))
            #expect(recorder.events == ["stop"])
            #expect(sleep.scheduled == nil)
            defaults.set(try JSONEncoder().encode(SleepRule.once(.distantPast)), forKey: "scheduledSleep")
            let relaunched = scheduler(defaults, recorder)
            #expect(relaunched.scheduled == nil)
            #expect(relaunched.message != nil)
            #expect(recorder.events == ["stop"])
        }
    }

    @Test func sleepThroughDeadlineNeverSleepsAgainOnWake() {
        withDefaults { defaults in
            let recorder = Recorder()
            let sleep = scheduler(defaults, recorder)
            let date = Date().addingTimeInterval(0.1)
            #expect(sleep.schedule(.once(date)))
            sleep.willSleep(Notification(name: NSWorkspace.willSleepNotification))
            Thread.sleep(forTimeInterval: 0.15)
            sleep.checkDeadline(at: Date())
            #expect(recorder.events.isEmpty)
            sleep.didWake(Notification(name: NSWorkspace.didWakeNotification))
            #expect(recorder.events == ["stop"])
            #expect(sleep.scheduled == nil)
            #expect(sleep.message != nil)
        }
    }

    @Test func earlierWakePreservesCountdownDeadline() {
        withDefaults { defaults in
            let recorder = Recorder()
            let rule = SleepRule.countdown(minutes: "90", from: Date())!
            var sleep = scheduler(defaults, recorder)
            #expect(sleep.schedule(rule))
            let original = sleep.scheduled
            sleep.willSleep(Notification(name: NSWorkspace.willSleepNotification))
            sleep.didWake(Notification(name: NSWorkspace.didWakeNotification))
            #expect(original == sleep.scheduled)
            sleep = scheduler(defaults, recorder)
            #expect(original == sleep.scheduled)
            #expect(recorder.events.isEmpty)
        }
    }

    @Test func timerFiresWhileInputIsPaused() {
        withDefaults { defaults in
            let recorder = Recorder()
            let sleep = scheduler(defaults, recorder)
            #expect(sleep.schedule(.once(Date().addingTimeInterval(0.15))))
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
            #expect(recorder.events == ["stop", "sleep"])
            #expect(sleep.scheduled == nil)
        }
    }
}
