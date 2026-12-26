// Render the actual SwiftUI views in offscreen windows. No real password, input,
// power-management requests to sleep the Mac, or on-screen cover is involved.
import SwiftUI

@main
struct Snapshots {
    @MainActor
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        app.finishLaunching()
        let lang = AppLanguage.current
        precondition(lang.strings.count >= 90)
        let output = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(lang.rawValue)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let domain = "AIAwakeLockscreen.snapshots.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        defaults.set(false, forKey: "startOnLaunch")
        defaults.set(false, forKey: "simulatesInput")
        let awake = AwakeController(defaults: defaults, checkInputPermission: { false })
        let scheduler = SleepScheduler(defaults: defaults, stopKeepingAwake: {}, requestSleep: {})
        let lock = ScreenLockController(awake: awake, sleep: scheduler, presenter: LockWindows(), sendKey: { _ in false })
        awake.start()
        defer { awake.stop(); scheduler.cancel() }
        func capture<V: View>(_ label: String, _ view: V, size: NSSize? = nil, dark: Bool = false) throws {
            let root = view.environment(\.locale, lang.locale).background(Color(nsColor: .windowBackgroundColor))
            let host = NSHostingView(rootView: root)
            let target = size ?? host.fittingSize
            host.sizingOptions = []
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: target), styleMask: .borderless, backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            window.contentView = host
            window.setContentSize(target)
            window.displayIfNeeded()
            host.layoutSubtreeIfNeeded()
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { fatalError(label) }
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let image = bitmap.representation(using: .png, properties: [:])!
            try image.write(to: output.appendingPathComponent(label + ".png"))
            print(lang.rawValue, label, Int(target.width), Int(target.height))
        }
        func menu() -> MenuView { MenuView(controller: awake, sleep: scheduler, screenLock: lock) }
        try capture("menu", menu())
        try capture("cover", LockScreenView(lock: lock), size: .init(width: 1040, height: 650), dark: true)
        try capture("password", LockPasswordEditor(lock: lock, mode: .createAndLock).padding(14).frame(width: 390))
        try capture("sleep", SleepEditor(sleep: scheduler, controller: awake, close: {}).padding(14).frame(width: 390))
        scheduler.schedule(.countdown(minutes: "30", from: Date())!)
        try capture("countdown", SleepEditor(sleep: scheduler, controller: awake, close: {}).padding(14).frame(width: 390))
        scheduler.schedule(.daily(hour: 23, minute: 45))
        awake.simulatesInput = true
        awake.action = .both
        try capture("advanced", menu(), dark: true)
    }
}
