import Foundation
import Testing
@testable import AIAwakeLockscreen

@MainActor
struct InputPermissionTests {
    private final class Access {
        var granted = false
    }

    private func withController(_ body: (AwakeController, Access) -> Void) {
        let name = "AIAwakeLockscreen.permissions.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.set(false, forKey: "startOnLaunch")
        defaults.set(180, forKey: "intervalValue")
        defaults.set("key", forKey: "action")
        defaults.set(106, forKey: "functionKey")
        let access = Access()
        let controller = AwakeController(defaults: defaults, checkInputPermission: { access.granted })
        defer {
            controller.stop()
            defaults.removePersistentDomain(forName: name)
        }
        body(controller, access)
    }

    @Test func grantAndRevokeDuringSession() {
        withController { controller, access in
            controller.start()
            #expect(controller.isRunning)
            #expect(!controller.hasPermission)
            #expect(controller.nextActionAt == nil)
            #expect(controller.statusLines.first == tr("awake.on"))

            access.granted = true
            RunLoop.main.run(until: Date().addingTimeInterval(1.5))
            #expect(controller.hasPermission)
            #expect(controller.nextActionAt != nil)
            #expect(controller.statusLines.first == tr("awake.sent", "0"))

            access.granted = false
            controller.performNow()
            #expect(!controller.hasPermission)
            #expect(controller.isRunning)
            #expect(controller.actionCount == 0)
            #expect(controller.lastActionAt == nil)
            #expect(controller.nextActionAt == nil)
        }
    }

    @Test func refreshWhilePausedDoesNotStartOrResetTheSession() {
        withController { controller, access in
            access.granted = true
            controller.refreshPermission()
            #expect(controller.hasPermission)
            #expect(!controller.isRunning)
            #expect(controller.nextActionAt == nil)
            controller.start()
            #expect(controller.hasPermission)
            #expect(controller.intervalSeconds == 180)
            #expect(controller.functionKey == .f16)
            #expect(controller.onlyWhenIdle)
            controller.stop()
            access.granted = false
            controller.refreshPermission()
            #expect(!controller.hasPermission)
            #expect(!controller.isRunning)
        }
    }
}
