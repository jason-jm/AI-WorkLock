import AppKit
import CoreGraphics

/// Read-only check. Never send events to the login screen or an inactive session.
enum DesktopSession {
    static var isInteractive: Bool {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        return session[kCGSessionOnConsoleKey] as? Bool == true
            && session[kCGSessionLoginDoneKey] as? Bool == true
            && session["CGSSessionScreenIsLocked"] as? Bool != true
    }
}

@MainActor
protocol LockPresenting: AnyObject {
    func show(_ lock: ScreenLockController) -> Bool
    func dismiss()
    var acceptsKeyEvents: Bool { get }
}

@MainActor
final class ScreenLockController: ObservableObject {
    enum Editor { case create, createAndLock, change }
    enum KeyState { case waiting, sending, needsPermission, inactive, failed }

    @Published private(set) var isLocked = false
    @Published private(set) var editor: Editor?
    @Published private(set) var busy = false
    @Published private(set) var failure: String?
    @Published private(set) var keyState: KeyState = .waiting
    @Published private(set) var sentCount = 0
    @Published private(set) var retrySeconds = 0

    private let awake: AwakeController
    private let sleep: SleepScheduler
    private let store: any LockPasswordStoring
    private let presenter: any LockPresenting
    private let sendKey: (FunctionKey) -> Bool
    private let uptime: () -> TimeInterval
    private var verifier: LockPassword?
    private var timer: Timer?
    private var nextKeyTime: TimeInterval = 0
    private var retryTime: TimeInterval = 0
    private var attempts = 0

    var key: FunctionKey { awake.functionKey }
    var interval: TimeInterval { awake.intervalSeconds }

    init(awake: AwakeController, sleep: SleepScheduler,
         store: any LockPasswordStoring = LockKeychain(),
         presenter: any LockPresenting,
         sendKey: @escaping (FunctionKey) -> Bool = InputSimulator.press,
         uptime: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.awake = awake
        self.sleep = sleep
        self.store = store
        self.presenter = presenter
        self.sendKey = sendKey
        self.uptime = uptime
    }

    deinit { timer?.invalidate() }

    /// Only access the keychain after the user selects the lock or password command.
    func prepare(lockImmediately: Bool) async {
        guard !isLocked, editor == nil, !busy else { return }
        busy = true
        failure = nil
        defer { busy = false }
        do {
            let stored = try await Task.detached(priority: .userInitiated) { [store] in
                try store.load()
            }.value
            if let stored {
                if lockImmediately {
                    begin(with: stored)
                } else {
                    editor = .change
                }
            } else {
                editor = lockImmediately ? .createAndLock : .create
            }
        } catch {
            failure = error.localizedDescription
        }
    }

    func cancelEditor() {
        guard !busy, !isLocked else { return }
        failure = nil
        editor = nil
    }

    func savePassword(current: String, new: String, confirmation: String) async {
        guard !isLocked, !busy, let editor else { return }
        guard new.utf8.count <= 1024 else {
            failure = tr("pass.long")
            return
        }
        guard new.trimmingCharacters(in: .whitespacesAndNewlines).count >= 6 else {
            failure = tr("pass.short")
            return
        }
        guard new == confirmation else {
            failure = tr("pass.mismatch")
            return
        }
        busy = true
        failure = nil
        defer { busy = false }
        do {
            let record = try await Task.detached(priority: .userInitiated) { [store] () throws -> LockPassword? in
                if editor == .change {
                    guard let old = try store.load(), old.matches(current) else { return nil }
                }
                let updated = try LockPassword(new)
                try store.save(updated, replacing: editor == .change)
                return updated
            }.value
            guard let record else {
                failure = tr("pass.oldWrong")
                return
            }
            self.editor = nil
            if editor == .createAndLock { begin(with: record) }
        } catch {
            failure = error.localizedDescription
        }
    }

    private func begin(with record: LockPassword) {
        guard !isLocked else { return }
        let date = Date()
        awake.beginLockedRun(at: date)
        sleep.setHeldForLock(true, at: date)
        verifier = record
        sentCount = 0
        attempts = 0
        retryTime = 0
        retrySeconds = 0
        keyState = .waiting
        isLocked = true
        guard presenter.show(self) else {
            finish()
            failure = tr("lock.failed")
            return
        }

        // The lock uses its own cooldown, independent of normal idle-only and action preferences.
        nextKeyTime = uptime()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.05
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        tick()
    }

    func tick() {
        guard isLocked else { return }
        let now = uptime()
        let seconds = max(0, Int((retryTime - now).rounded(.up)))
        if retrySeconds != seconds { retrySeconds = seconds }
        awake.refreshPermission()
        guard awake.simulatesInput else { setKeyState(.waiting); return }
        guard awake.hasPermission else { setKeyState(.needsPermission); return }
        guard presenter.acceptsKeyEvents else { setKeyState(.inactive); return }
        if now < nextKeyTime {
            if keyState == .inactive || keyState == .needsPermission { setKeyState(.waiting) }
            return
        }
        // Keep the configured cadence, never send a burst after a late tick.
        nextKeyTime = now - nextKeyTime < 1 ? nextKeyTime + interval : now + interval
        if sendKey(key) {
            sentCount += 1
            setKeyState(.sending)
        } else {
            setKeyState(.failed)
        }
    }

    private func setKeyState(_ state: KeyState) {
        if keyState != state { keyState = state }
    }

    func unlock(with password: String) async {
        guard isLocked, !busy, let verifier, !password.isEmpty, uptime() >= retryTime else { return }
        busy = true
        defer { busy = false }
        let matched = await Task.detached(priority: .userInitiated) {
            verifier.matches(password)
        }.value
        if matched {
            finish()
        } else {
            attempts += 1
            if attempts >= 5 {
                retrySeconds = min(60, 5 * (attempts - 4))
                retryTime = uptime() + Double(retrySeconds)
            }
            failure = tr("lock.wrong")
        }
    }

    private func finish() {
        timer?.invalidate()
        timer = nil
        verifier = nil
        failure = nil
        isLocked = false
        presenter.dismiss()
        let now = Date()
        sleep.setHeldForLock(false, at: now)
        awake.endLockedRun(at: now)
    }
}
