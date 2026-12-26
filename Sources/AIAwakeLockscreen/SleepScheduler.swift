import AppKit
import IOKit.pwr_mgt
import OSLog

/// One-off dates (including countdowns) are absolute. A daily time follows the local clock.
enum SleepRule: Codable, Equatable {
    case once(Date)
    case countdown(until: Date, minutes: Int)
    case daily(hour: Int, minute: Int)

    static func countdown(minutes: String, from now: Date) -> SleepRule? {
        guard let value = Int(minutes), (1...10080).contains(value) else { return nil }
        return .countdown(until: now.addingTimeInterval(TimeInterval(value * 60)), minutes: value)
    }

    func nextDate(after now: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case let .once(date), let .countdown(date, _):
            return date > now ? date : nil
        case let .daily(hour, minute):
            guard (0..<24).contains(hour), (0..<60).contains(minute) else { return nil }
            return calendar.nextDate(
                after: now,
                matching: DateComponents(hour: hour, minute: minute, second: 0),
                matchingPolicy: .nextTime, repeatedTimePolicy: .first
            )
        }
    }
}

struct ScheduledSleep: Equatable {
    let rule: SleepRule
    let date: Date
}

enum SystemSleep {
    /// A request from the current console user, equivalent to choosing Sleep in the Apple menu.
    static func request() throws {
        let connection = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
        guard connection != 0 else { throw Failure.unavailable }
        defer { IOServiceClose(connection) }
        let result = IOPMSleepSystem(connection)
        guard result == kIOReturnSuccess else { throw Failure.rejected(result) }
    }

    enum Failure: LocalizedError {
        case unavailable
        case rejected(IOReturn)

        var errorDescription: String? {
            switch self {
            case .unavailable: return tr("sleep.unavailable")
            case let .rejected(code):
                return tr("sleep.rejected", String(format: "0x%08X", code))
            }
        }
    }
}

@MainActor
final class SleepScheduler: NSObject, ObservableObject {
    @Published private(set) var scheduled: ScheduledSleep?
    @Published private(set) var message: String?

    private static let key = "scheduledSleep"
    private let defaults: UserDefaults
    private let stopKeepingAwake: () -> Void
    private let requestSleep: () throws -> Void
    private let log = Logger(subsystem: "com.local.KeepAwake", category: "sleep")
    private var timer: Timer?
    private var activity: NSObjectProtocol?
    private var suspended = false
    private var heldForLock = false

    init(defaults: UserDefaults = .standard, stopKeepingAwake: @escaping () -> Void,
         requestSleep: @escaping () throws -> Void = SystemSleep.request) {
        self.defaults = defaults
        self.stopKeepingAwake = stopKeepingAwake
        self.requestSleep = requestSleep
        super.init()

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(willSleep(_:)), name: NSWorkspace.willSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(didWake(_:)), name: NSWorkspace.didWakeNotification, object: nil)
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(self, selector: #selector(clockChanged(_:)), name: name, object: nil)
        }

        if let data = defaults.data(forKey: Self.key) {
            // Never put a newly launched Mac back to sleep for a deadline it missed.
            if let rule = try? JSONDecoder().decode(SleepRule.self, from: data),
               let date = rule.nextDate(after: Date()) {
                arm(ScheduledSleep(rule: rule, date: date))
            } else {
                defaults.removeObject(forKey: Self.key)
                message = tr("sleep.expired")
            }
        }
    }

    deinit {
        timer?.invalidate()
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
    }

    /// Leave an existing plan intact if the user is editing a date that has already passed.
    @discardableResult
    func schedule(_ rule: SleepRule) -> Bool {
        guard let date = rule.nextDate(after: Date()),
              let data = try? JSONEncoder().encode(rule) else { return false }
        message = nil
        defaults.set(data, forKey: Self.key)
        arm(ScheduledSleep(rule: rule, date: date))
        return true
    }

    func cancel() {
        message = nil
        defaults.removeObject(forKey: Self.key)
        arm(nil)
    }

    func dismissMessage() {
        message = nil
    }

    /// Preserve the user's rule. Expired occurrences must not put the Mac to sleep on unlock.
    func setHeldForLock(_ held: Bool, at now: Date) {
        guard held != heldForLock else { return }
        heldForLock = held
        if held {
            arm(scheduled)
        } else if let pending = scheduled {
            reschedule(after: now)
            if pending.date <= now {
                message = tr("sleep.skippedLock")
            }
        }
    }

    private func arm(_ next: ScheduledSleep?) {
        timer?.invalidate()
        timer = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        scheduled = next
        guard let next, !suspended, !heldForLock else { return }

        // Stay responsive to the deadline even with the menu closed and input simulation paused.
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "AI-Awake Lockscreen · " + tr("sleep.name")
        )
        let timer = Timer(fire: next.date, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkDeadline(at: Date()) }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Consume or advance the plan before contacting IOKit, including on failure.
    func checkDeadline(at now: Date) {
        guard !suspended, !heldForLock, let pending = scheduled else { return }
        guard now >= pending.date else {
            arm(pending)
            return
        }

        stopKeepingAwake()
        reschedule(after: now)
        guard now.timeIntervalSince(pending.date) < 60 else {
            message = tr("sleep.skippedLate")
            return
        }
        do {
            message = nil
            try requestSleep()
            log.notice("System sleep requested")
        } catch {
            message = error.localizedDescription
            log.error("Sleep request failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func reschedule(after now: Date) {
        guard let rule = scheduled?.rule else { return }
        if let date = rule.nextDate(after: now) {
            arm(ScheduledSleep(rule: rule, date: date))
        } else {
            cancel()
        }
    }

    @objc func willSleep(_ notification: Notification) {
        suspended = true
        arm(scheduled)
    }

    @objc func didWake(_ notification: Notification) {
        suspended = false
        guard !heldForLock else { return }
        let now = Date()
        if let pending = scheduled, pending.date <= now {
            stopKeepingAwake()
            reschedule(after: now)
            message = tr("sleep.already")
        } else {
            reschedule(after: now)
        }
    }

    @objc private func clockChanged(_ notification: Notification) {
        guard !suspended, !heldForLock, let pending = scheduled else { return }
        let now = Date()
        if now >= pending.date {
            checkDeadline(at: now)
        } else {
            reschedule(after: now)
        }
    }
}
