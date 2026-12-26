import AppKit
import Testing
@testable import AIAwakeLockscreen

private final class TestPasswordStore: LockPasswordStoring, @unchecked Sendable {
    private let mutex = NSLock()
    private var value: LockPassword?
    func load() throws -> LockPassword? { mutex.withLock { value } }
    func save(_ password: LockPassword, replacing: Bool) throws {
        try mutex.withLock {
            guard replacing == (value != nil) else { throw LockPassword.Failure.invalid }
            value = password
        }
    }
}

@MainActor
struct ScreenLockTests {
    private final class Surface: LockPresenting {
        var acceptsKeyEvents = true
        var permission = true
        var shown = 0
        var visible = false
        var canPresent = true
        var sent: [FunctionKey] = []
        var sleeps = 0
        var clock: TimeInterval = 0
        func show(_ lock: ScreenLockController) -> Bool {
            shown += 1
            visible = canPresent
            return canPresent
        }
        func dismiss() { visible = false }
    }

    private func withLock(_ run: (AwakeController, SleepScheduler, ScreenLockController, Surface) async throws -> Void) async rethrows {
        let name = "AIAwakeLockscreen.cover.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.set(false, forKey: "startOnLaunch")
        defaults.set(180, forKey: "intervalValue")
        defaults.set(30, forKey: "autoStopMinutes")
        let surface = Surface()
        let awake = AwakeController(defaults: defaults, checkInputPermission: { surface.permission })
        let sleep = SleepScheduler(defaults: defaults, stopKeepingAwake: awake.stop,
                                   requestSleep: { surface.sleeps += 1 })
        let lock = ScreenLockController(awake: awake, sleep: sleep, store: TestPasswordStore(),
                                        presenter: surface, sendKey: { key in
            surface.sent.append(key)
            return true
        }, uptime: { surface.clock })
        defer {
            awake.stop()
            sleep.cancel()
            defaults.removePersistentDomain(forName: name)
        }
        try await run(awake, sleep, lock, surface)
    }

    private func create(_ lock: ScreenLockController, immediately: Bool = true) async {
        await lock.prepare(lockImmediately: immediately)
        await lock.savePassword(current: "", new: "demo-for-test", confirmation: "demo-for-test")
    }

    @Test func configureAndChangePasswordWithoutAccidentalLock() async {
        await withLock { awake, _, lock, surface in
            await lock.prepare(lockImmediately: false)
            #expect(lock.editor == .create)
            await lock.savePassword(current: "", new: "ab", confirmation: "ab")
            #expect(lock.failure != nil)
            await lock.savePassword(current: "", new: "new-test-password", confirmation: "no-match")
            #expect(lock.failure != nil)
            lock.cancelEditor()
            await create(lock, immediately: false)
            #expect(lock.editor == nil && !lock.isLocked && !awake.isRunning)
            await lock.prepare(lockImmediately: false)
            #expect(lock.editor == .change)
            await lock.savePassword(current: "wrong", new: "new-test-password", confirmation: "new-test-password")
            #expect(lock.failure != nil && lock.editor == .change)
            await lock.savePassword(current: "demo-for-test", new: "new-test-password", confirmation: "new-test-password")
            #expect(!lock.isLocked && surface.shown == 0)
            await lock.prepare(lockImmediately: true)
            await lock.unlock(with: "demo-for-test")
            #expect(lock.isLocked && surface.visible)
            await lock.unlock(with: "new-test-password")
            #expect(!lock.isLocked && !surface.visible)
        }
    }

    @Test func keyRepeatsRegardlessOfIdleSettingAndMouseMode() async {
        await withLock { awake, _, lock, surface in
            #expect(awake.action == .mouse && awake.onlyWhenIdle)
            await create(lock)
            #expect(lock.isLocked && awake.isRunning && surface.visible)
            #expect(awake.nextActionAt == nil && awake.stopAt == nil)
            #expect(surface.sent == [.f16])
            surface.clock = 179
            lock.tick()
            #expect(surface.sent == [.f16])
            surface.clock = 180
            lock.tick()
            surface.clock = 360
            lock.tick()
            #expect(surface.sent == [.f16, .f16, .f16])
            await lock.prepare(lockImmediately: true)
            #expect(surface.shown == 1)
            await lock.unlock(with: "bad-entry")
            #expect(lock.isLocked && surface.visible)
            surface.clock = 540
            lock.tick()
            #expect(lock.sentCount == 4)
            await lock.unlock(with: "demo-for-test")
            #expect(!lock.isLocked && !awake.isRunning && !surface.visible)
            surface.clock = 720
            lock.tick()
            #expect(surface.sent.count == 4)
            #expect(awake.action == .mouse && awake.onlyWhenIdle && awake.intervalValue == 180)
        }
    }

    @Test func userCanKeepTheCoverWithoutSendingAnyKeys() async {
        await withLock { awake, _, lock, surface in
            awake.simulatesInput = false
            await create(lock)
            surface.clock = 3600
            lock.tick()
            #expect(awake.isRunning && lock.isLocked && surface.sent.isEmpty)
            await lock.unlock(with: "demo-for-test")
            #expect(!awake.isRunning && !awake.simulatesInput)
        }
    }

    @Test func noInputOutsideCoverOrWithoutPermissionAndNoBursts() async {
        await withLock { awake, _, lock, surface in
            awake.functionKey = .f18
            awake.intervalValue = 2
            awake.intervalUnit = .minutes
            surface.permission = false
            await create(lock)
            #expect(lock.isLocked && awake.isRunning && lock.keyState == .needsPermission)
            #expect(surface.sent.isEmpty)
            surface.permission = true
            surface.acceptsKeyEvents = false
            surface.clock = 240
            lock.tick()
            #expect(lock.keyState == .inactive && surface.sent.isEmpty)
            surface.acceptsKeyEvents = true
            lock.tick()
            #expect(surface.sent == [.f18])
            surface.clock = 359
            lock.tick()
            #expect(surface.sent == [.f18])
            surface.clock = 360
            lock.tick()
            surface.clock = 2000
            lock.tick()
            lock.tick()
            #expect(surface.sent == [.f18, .f18, .f18])
            await lock.unlock(with: "demo-for-test")
        }
    }

    @Test func passwordRetriesAreLimitedAndKeysKeepGoing() async {
        await withLock { _, _, lock, surface in
            await create(lock)
            for _ in 0..<5 { await lock.unlock(with: "wrong") }
            #expect(lock.retrySeconds > 0)
            await lock.unlock(with: "demo-for-test")
            #expect(lock.isLocked)
            surface.clock = 180
            lock.tick()
            #expect(lock.retrySeconds == 0 && surface.sent.count == 2)
            await lock.unlock(with: "demo-for-test")
            #expect(!lock.isLocked)
        }
    }

    @Test func protectingWorkSurvivesSystemSleepAndWake() async {
        await withLock { awake, sleep, lock, surface in
            awake.start()
            let original = awake.stopAt!
            await create(lock)
            let date = Date().addingTimeInterval(0.15)
            #expect(sleep.schedule(.once(date)))
            sleep.willSleep(Notification(name: NSWorkspace.willSleepNotification))
            try? await Task.sleep(for: .milliseconds(250))
            sleep.didWake(Notification(name: NSWorkspace.didWakeNotification))
            sleep.checkDeadline(at: Date())
            #expect(awake.isRunning && lock.isLocked && surface.sleeps == 0)
            await lock.unlock(with: "demo-for-test")
            #expect(awake.isRunning && awake.autoStopMinutes == 30 && awake.stopAt! > original)
            #expect(sleep.scheduled == nil && sleep.message != nil)
            #expect(awake.nextActionAt! > Date().addingTimeInterval(170))
        }
    }

    @Test func failedWindowSetupRestoresOriginalState() async {
        await withLock { awake, sleep, lock, surface in
            let date = Date().addingTimeInterval(3600)
            #expect(sleep.schedule(.once(date)))
            surface.canPresent = false
            await create(lock)
            #expect(!lock.isLocked && lock.failure != nil)
            #expect(!awake.isRunning && !surface.visible && surface.sent.isEmpty)
            #expect(sleep.scheduled?.date == date)
            sleep.checkDeadline(at: date)
            #expect(surface.sleeps == 1)
        }
    }

    @Test func saltedRecordsValidateWithoutSavingPlaintext() throws {
        let value = "case-sensitive-Demo-密碼"
        let first = try LockPassword(value)
        let second = try LockPassword(value)
        let backup = try JSONEncoder().encode(first)
        #expect(!String(decoding: backup, as: UTF8.self).contains(value))
        #expect(try JSONEncoder().encode(second) != backup)
        let restored = try JSONDecoder().decode(LockPassword.self, from: backup)
        #expect(restored.matches(value))
        #expect(!restored.matches(value.lowercased()))
        #expect(!restored.matches(""))
    }
}
