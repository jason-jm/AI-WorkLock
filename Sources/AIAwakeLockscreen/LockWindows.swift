import AppKit
import SwiftUI

/// A privacy cover inside this process. System authentication, Force Quit, power
/// controls and other macOS security surfaces stay under the OS's control.
@MainActor
final class LockWindows: NSObject, LockPresenting {
    private var windows: [NSWindow] = []
    private weak var lock: ScreenLockController?
    private var previousOptions: NSApplication.PresentationOptions?

    var acceptsKeyEvents: Bool {
        NSApp.isActive && DesktopSession.isInteractive &&
            windows.contains { $0.isKeyWindow && $0.isVisible && $0.isOnActiveSpace }
    }

    func show(_ lock: ScreenLockController) -> Bool {
        guard windows.isEmpty, !NSScreen.screens.isEmpty else { return false }
        self.lock = lock
        previousOptions = NSApp.presentationOptions
        NSApp.keyWindow?.orderOut(nil)
        NSApp.presentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching, .disableHideApplication]
        NotificationCenter.default.addObserver(self, selector: #selector(displaysChanged(_:)),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        rebuild()
        return !windows.isEmpty && windows.allSatisfy(\.isVisible)
    }

    func dismiss() {
        NotificationCenter.default.removeObserver(self)
        lock = nil
        if let previousOptions { NSApp.presentationOptions = previousOptions }
        previousOptions = nil
        windows.forEach { $0.orderOut(nil); $0.contentView = nil }
        windows.removeAll()
    }

    @objc private func displaysChanged(_ notification: Notification) {
        rebuild()
    }

    private func rebuild() {
        let screens = NSScreen.screens
        guard let lock, !screens.isEmpty else { return }
        let old = windows
        let pointer = NSEvent.mouseLocation
        let active = screens.firstIndex { $0.frame.contains(pointer) } ?? 0
        windows = screens.map { screen in
            let window = CoverWindow(contentRect: screen.frame, styleMask: .borderless,
                                     backing: .buffered, defer: false)
            window.level = .init(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications,
                                         .stationary, .ignoresCycle]
            window.backgroundColor = .black
            window.isOpaque = true
            window.hasShadow = false
            window.isMovable = false
            window.canHide = false
            window.hidesOnDeactivate = false
            window.isReleasedWhenClosed = false
            window.isRestorable = false
            window.animationBehavior = .none
            window.title = "AI-Awake Lockscreen · " + tr("lock.name")
            let content = NSHostingView(rootView: LockScreenView(lock: lock))
            content.sizingOptions = []
            window.contentView = content
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
            return window
        }
        if #available(macOS 14, *) { NSApp.activate() }
        else { NSApp.activate(ignoringOtherApps: true) }
        windows[active].makeKeyAndOrderFront(nil)
        // Cover replacement displays before removing any old windows.
        old.forEach { $0.orderOut(nil); $0.contentView = nil }
    }
}

private final class CoverWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    override func cancelOperation(_ sender: Any?) {}
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command), let key = event.charactersIgnoringModifiers,
           ["q", "w", "m", "h"].contains(key.lowercased()) { return true }
        return super.performKeyEquivalent(with: event)
    }

    override func sendEvent(_ event: NSEvent) {
        // A scheduled function key must not edit the password or submit the form.
        if (event.type == .keyDown || event.type == .keyUp),
           FunctionKey(rawValue: Int(event.keyCode)) != nil { return }
        super.sendEvent(event)
    }
}
