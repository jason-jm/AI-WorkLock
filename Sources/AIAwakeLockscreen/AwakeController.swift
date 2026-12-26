import AppKit
import OSLog
import ServiceManagement

enum AwakeAction: String, CaseIterable, Identifiable {
    case mouse, key, both

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mouse: tr("input.mouse")
        case .key: tr("input.key")
        case .both: tr("input.both")
        }
    }
}

enum IntervalUnit: Int, CaseIterable, Identifiable {
    case seconds = 1, minutes = 60

    var id: Int { rawValue }
    var title: String { self == .seconds ? tr("input.seconds") : tr("input.minutes") }
}

@MainActor
final class AwakeController: ObservableObject {
    /// Minutes; 0 means never stop automatically.
    static let autoStopOptions = [0, 30, 60, 120, 240, 480]
    private static let minimumInterval = 5

    private enum Keys {
        static let simulate = "simulatesInput"
        static let action = "action"
        static let functionKey = "functionKey"
        static let intervalValue = "intervalValue"
        static let intervalUnit = "intervalUnit"
        static let onlyWhenIdle = "onlyWhenIdle"
        static let autoStopMinutes = "autoStopMinutes"
        static let startOnLaunch = "startOnLaunch"
    }

    private let defaults: UserDefaults
    private let checkInputPermission: () -> Bool
    private let log = Logger(subsystem: "com.local.KeepAwake", category: "awake")

    // MARK: Settings

    @Published var simulatesInput: Bool {
        didSet {
            defaults.set(simulatesInput, forKey: Keys.simulate)
            refreshPermission()
        }
    }
    @Published var action: AwakeAction {
        didSet { defaults.set(action.rawValue, forKey: Keys.action) }
    }
    @Published var functionKey: FunctionKey {
        didSet { defaults.set(functionKey.rawValue, forKey: Keys.functionKey) }
    }
    @Published var intervalValue: Int {
        didSet { defaults.set(intervalValue, forKey: Keys.intervalValue) }
    }
    @Published var intervalUnit: IntervalUnit {
        didSet {
            defaults.set(intervalUnit.rawValue, forKey: Keys.intervalUnit)
            intervalValue = Self.validInterval(intervalValue, in: intervalUnit)
        }
    }
    /// Only act after the user has been away for a full interval, so normal use is never disturbed.
    @Published var onlyWhenIdle: Bool {
        didSet { defaults.set(onlyWhenIdle, forKey: Keys.onlyWhenIdle) }
    }
    @Published var autoStopMinutes: Int {
        didSet {
            defaults.set(autoStopMinutes, forKey: Keys.autoStopMinutes)
            if isRunning { scheduleAutoStop() }
        }
    }
    @Published var startOnLaunch: Bool {
        didSet { defaults.set(startOnLaunch, forKey: Keys.startOnLaunch) }
    }

    // MARK: State

    @Published private(set) var isRunning = false
    @Published private(set) var startedAt: Date?
    @Published private(set) var lastActionAt: Date?
    @Published private(set) var actionCount = 0
    @Published private(set) var stopAt: Date?
    @Published private(set) var hasPermission: Bool
    @Published private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published private(set) var loginItemMessage: String?
    /// Ticks every second while running so countdowns in the UI stay current.
    @Published private(set) var now = Date()

    private var timer: Timer?
    private var activity: NSObjectProtocol?
    private struct LockedRun {
        let wasRunning: Bool
        let remainingUntilStop: TimeInterval?
    }
    private var lockedRun: LockedRun?
    private var lastUnlock: Date?

    init(defaults: UserDefaults = .standard,
         checkInputPermission: @escaping () -> Bool = { InputSimulator.hasPermission }) {
        self.defaults = defaults
        self.checkInputPermission = checkInputPermission
        // Read persisted choices before applying defaults, including after a relaunch.
        let hasLegacyInput = [Keys.action, Keys.intervalValue, Keys.functionKey, Keys.onlyWhenIdle]
            .contains { defaults.object(forKey: $0) != nil }
        let input = (defaults.object(forKey: Keys.simulate) as? Bool) ?? hasLegacyInput
        simulatesInput = input
        hasPermission = input && checkInputPermission()
        action = AwakeAction(rawValue: defaults.string(forKey: Keys.action) ?? "") ?? .mouse
        functionKey = FunctionKey(rawValue: defaults.integer(forKey: Keys.functionKey)) ?? .f16
        let unit = IntervalUnit(rawValue: defaults.integer(forKey: Keys.intervalUnit)) ?? .seconds
        intervalUnit = unit
        intervalValue = Self.validInterval(defaults.object(forKey: Keys.intervalValue) as? Int ?? 30, in: unit)
        onlyWhenIdle = defaults.object(forKey: Keys.onlyWhenIdle) as? Bool ?? true
        let stop = defaults.integer(forKey: Keys.autoStopMinutes)
        autoStopMinutes = Self.autoStopOptions.contains(stop) ? stop : 0
        startOnLaunch = defaults.object(forKey: Keys.startOnLaunch) == nil || defaults.bool(forKey: Keys.startOnLaunch)

        if startOnLaunch {
            DispatchQueue.main.async { [weak self] in self?.start() }
        }
    }

    static func validInterval(_ value: Int, in unit: IntervalUnit) -> Int {
        min(999, max(unit == .seconds ? minimumInterval : 1, value))
    }

    var intervalSeconds: TimeInterval {
        TimeInterval(Self.validInterval(intervalValue, in: intervalUnit) * intervalUnit.rawValue)
    }

    // MARK: Running

    func start() {
        guard !isRunning else { return }
        // Wake assertions need no input privileges. Only ask on an explicit user action.
        refreshPermission()

        isRunning = true
        startedAt = Date()
        lastUnlock = nil
        lastActionAt = nil
        actionCount = 0
        now = Date()
        scheduleAutoStop()

        // One activity keeps the Mac and display awake, independently of simulated input.
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleDisplaySleepDisabled],
            reason: tr("awake.toggle")
        )

        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        log.notice("started: interval=\(self.intervalSeconds)s action=\(self.action.rawValue, privacy: .public) idleOnly=\(self.onlyWhenIdle) permission=\(self.hasPermission)")
    }

    func stop() {
        guard isRunning, lockedRun == nil else { return }
        timer?.invalidate()
        timer = nil
        if let activity {
            ProcessInfo.processInfo.endActivity(activity)
        }
        activity = nil
        isRunning = false
        stopAt = nil
        log.notice("stopped")
    }

    /// The application lock has its own periodic key sender. Suspend normal actions and deadlines.
    func beginLockedRun(at date: Date) {
        guard lockedRun == nil else { return }
        let previous = LockedRun(wasRunning: isRunning,
                                 remainingUntilStop: stopAt.map { max(0, $0.timeIntervalSince(date)) })
        if !isRunning { start() }
        lockedRun = previous
        stopAt = nil
    }

    func endLockedRun(at date: Date) {
        guard let previous = lockedRun else { return }
        lockedRun = nil
        if !previous.wasRunning {
            stop()
            return
        }
        lastUnlock = date
        now = date
        stopAt = previous.remainingUntilStop.map { date.addingTimeInterval($0) }
    }

    /// Runs the configured action right away, regardless of the schedule.
    func performNow() {
        guard lockedRun == nil, simulatesInput else { return }
        refreshPermission()
        guard hasPermission, DesktopSession.isInteractive else { return }
        let sent: Bool
        switch action {
        case .mouse:
            sent = InputSimulator.nudgeMouse()
        case .key:
            sent = InputSimulator.press(functionKey)
        case .both:
            let moved = InputSimulator.nudgeMouse()
            sent = InputSimulator.press(functionKey) && moved
        }
        guard sent else { return }
        lastActionAt = Date()
        actionCount += 1
        log.notice("performed \(self.action.rawValue, privacy: .public) #\(self.actionCount) permission=\(self.hasPermission)")
    }

    private func tick() {
        guard lockedRun == nil else { return }
        // Avoid publishing a fresh date every second when there's no countdown.
        guard simulatesInput || stopAt != nil else { return }
        now = Date()
        refreshPermission()

        if let stopAt, now >= stopAt {
            stop()
            return
        }
        if let next = nextActionAt, now >= next {
            performNow()
        }
    }

    /// When the next action fires; in idle-only mode this keeps moving while the user is active.
    var nextActionAt: Date? {
        guard lockedRun == nil, isRunning, simulatesInput, hasPermission, let startedAt else { return nil }
        let baseline = max(lastActionAt ?? startedAt, lastUnlock ?? startedAt)
        var next = baseline.addingTimeInterval(intervalSeconds)
        if onlyWhenIdle {
            let lastInput = now.addingTimeInterval(-InputSimulator.idleSeconds)
            next = max(next, lastInput.addingTimeInterval(intervalSeconds))
        }
        return next
    }

    private func scheduleAutoStop() {
        guard lockedRun == nil else { return }
        stopAt = autoStopMinutes > 0 ? Date().addingTimeInterval(TimeInterval(autoStopMinutes * 60)) : nil
    }

    // MARK: Permission & login item

    func refreshPermission() {
        let granted = simulatesInput && checkInputPermission()
        guard granted != hasPermission else { return }
        log.notice("permission changed: \(granted)")
        hasPermission = granted
    }

    func requestInputAccess() {
        guard simulatesInput else { return }
        refreshPermission()
        guard !hasPermission else { return }
        InputSimulator.requestPermission()
        refreshPermission()
        if !hasPermission { InputSimulator.openAccessibilitySettings() }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginItemMessage = nil
        } catch {
            loginItemMessage = error.localizedDescription
        }
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled
        if status == .requiresApproval {
            loginItemMessage = tr("login.allow")
        }
    }

    // MARK: Display

    var statusLines: [String] {
        guard isRunning else { return [tr("awake.off")] }
        if lockedRun != nil { return [tr("awake.lock")] }
        var first = tr("awake.on")
        if simulatesInput && hasPermission {
            first = tr("awake.sent", String(actionCount))
            if let lastActionAt {
                first += " · " + tr("awake.last", AppLanguage.clock(lastActionAt, seconds: true))
            }
        }
        var second: [String] = []
        if let next = nextActionAt {
            let seconds = max(0, Int(next.timeIntervalSince(now).rounded(.up)))
            second.append(tr("awake.next", Self.format(seconds: seconds)))
        }
        if let stopAt {
            second.append(tr("awake.stopAt", AppLanguage.clock(stopAt, seconds: true)))
        }
        return second.isEmpty ? [first] : [first, second.joined(separator: " · ")]
    }

    static func autoStopTitle(_ minutes: Int) -> String {
        minutes == 0 ? tr("auto.never") : tr("auto.after", format(seconds: minutes * 60))
    }

    static func format(seconds: Int) -> String {
        AppLanguage.current.duration(seconds)
    }
}
