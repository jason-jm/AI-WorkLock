import AppKit
import CoreGraphics

/// Function keys that have no default system binding, so pressing them is harmless.
/// F14/F15 are skipped on purpose: macOS maps them to display brightness.
enum FunctionKey: Int, CaseIterable, Identifiable {
    case f13 = 105, f16 = 106, f17 = 64, f18 = 79, f19 = 80

    var id: Int { rawValue }
    var keyCode: CGKeyCode { CGKeyCode(rawValue) }

    var title: String {
        switch self {
        case .f13: "F13"
        case .f16: "F16"
        case .f17: "F17"
        case .f18: "F18"
        case .f19: "F19"
        }
    }
}

enum InputSimulator {
    /// Posting synthetic events requires the Accessibility permission
    /// (named 「设备控制和数据访问」 in newer macOS). AXIsProcessTrusted reflects a grant without relaunching.
    static var hasPermission: Bool { AXIsProcessTrusted() || CGPreflightPostEventAccess() }

    /// Shows the system prompt and adds the app to the Accessibility list.
    @discardableResult
    static func requestPermission() -> Bool { CGRequestPostEventAccess() }

    static func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    /// Seconds since the last keyboard/mouse/trackpad input from any source.
    static var idleSeconds: TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
    }

    /// Moves the cursor by one point and straight back, so it doesn't visibly drift.
    static func nudgeMouse() -> Bool {
        guard let current = CGEvent(source: nil)?.location else { return false }
        let source = CGEventSource(stateID: .hidSystemState)
        let offset = CGPoint(x: current.x + 1, y: current.y + 1)
        guard let out = CGEvent(mouseEventSource: source, mouseType: .mouseMoved,
                                mouseCursorPosition: offset, mouseButton: .left),
              let back = CGEvent(mouseEventSource: source, mouseType: .mouseMoved,
                                 mouseCursorPosition: current, mouseButton: .left) else { return false }
        out.post(tap: .cghidEventTap)
        back.post(tap: .cghidEventTap)
        return true
    }

    @discardableResult
    static func press(_ key: FunctionKey) -> Bool {
        let source = CGEventSource(stateID: .hidSystemState)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: key.keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: key.keyCode, keyDown: false) else {
            return false
        }
        down.flags = []
        up.flags = []
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        return true
    }
}
