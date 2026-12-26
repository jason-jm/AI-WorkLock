import SwiftUI

@main
struct AIAwakeLockscreenApp: App {
    @StateObject private var controller: AwakeController
    @StateObject private var sleep: SleepScheduler
    @StateObject private var screenLock: ScreenLockController

    init() {
        let controller = AwakeController()
        let sleep = SleepScheduler(stopKeepingAwake: controller.stop)
        _controller = StateObject(wrappedValue: controller)
        _sleep = StateObject(wrappedValue: sleep)
        _screenLock = StateObject(wrappedValue: ScreenLockController(awake: controller, sleep: sleep, presenter: LockWindows()))
    }

    var body: some Scene {
        MenuBarExtra {
            MenuView(controller: controller, sleep: sleep, screenLock: screenLock)
        } label: {
            Image(systemName: screenLock.isLocked ? "lock.fill" : controller.isRunning ? "cup.and.saucer.fill"
                  : sleep.scheduled == nil ? "cup.and.saucer" : "moon.zzz")
        }
        .menuBarExtraStyle(.window)
    }
}
