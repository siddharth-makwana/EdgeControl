import AppKit
import CoreGraphics
import ObjectiveC

// MARK: - Media keys

enum MediaKey: Int {
    case soundUp = 0, soundDown = 1, brightnessUp = 2, brightnessDown = 3
    case mute = 7, play = 16, next = 17, previous = 18
    case illuminationUp = 21, illuminationDown = 22
}

enum Keys {
    /// Posts a media key press (down + up) the same way the keyboard does.
    static func post(_ key: MediaKey, precise: Bool = false) {
        let extra: UInt = precise ? (NSEvent.ModifierFlags.shift.rawValue | NSEvent.ModifierFlags.option.rawValue) : 0
        send(key.rawValue, down: true, extra: extra)
        send(key.rawValue, down: false, extra: extra)
    }

    private static func send(_ code: Int, down: Bool, extra: UInt) {
        let state = down ? 0xA : 0xB
        let flags = NSEvent.ModifierFlags(rawValue: UInt(state << 8) | extra)
        let event = NSEvent.otherEvent(with: .systemDefined,
                                       location: .zero,
                                       modifierFlags: flags,
                                       timestamp: 0,
                                       windowNumber: 0,
                                       context: nil,
                                       subtype: 8,
                                       data1: (code << 16) | (state << 8),
                                       data2: -1)
        event?.cgEvent?.post(tap: .cghidEventTap)
    }

    /// Posts a regular key chord (virtual key code + modifier flags).
    static func chord(_ virtualKey: CGKeyCode, flags: CGEventFlags) {
        for down in [true, false] {
            if let e = CGEvent(keyboardEventSource: nil, virtualKey: virtualKey, keyDown: down) {
                e.flags = flags
                e.post(tap: .cghidEventTap)
            }
        }
    }
}

// MARK: - Keyboard backlight (private CoreBrightness, with media-key fallback)

final class KeyboardBacklight {
    static let shared = KeyboardBacklight()

    private typealias GetFn = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias SetFn = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool

    private var client: AnyObject?
    private var getFn: GetFn?
    private var setFn: SetFn?
    private let keyboardID: UInt64 = 1
    private var loaded = false

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        _ = dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY)
        guard let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return }
        let getSel = NSSelectorFromString("brightnessForKeyboard:")
        let setSel = NSSelectorFromString("setBrightness:forKeyboard:")
        guard let getM = class_getInstanceMethod(cls, getSel),
              let setM = class_getInstanceMethod(cls, setSel) else { return }
        // The setter must return BOOL for our function type to be valid.
        let ret = method_copyReturnType(setM)
        defer { free(ret) }
        let retType = String(cString: ret)
        guard retType == "B" || retType == "c" else { return }
        getFn = unsafeBitCast(method_getImplementation(getM), to: GetFn.self)
        setFn = unsafeBitCast(method_getImplementation(setM), to: SetFn.self)
        client = cls.init()
    }

    /// Changes keyboard backlight by one step (1/16). Falls back to media keys.
    func step(up: Bool) {
        loadIfNeeded()
        if let client = client, let getFn = getFn, let setFn = setFn {
            let current = getFn(client, NSSelectorFromString("brightnessForKeyboard:"), keyboardID)
            if current >= 0 && current <= 1 {
                let target = min(max(current + (up ? 1.0 / 16.0 : -1.0 / 16.0), 0), 1)
                if setFn(client, NSSelectorFromString("setBrightness:forKeyboard:"), target, keyboardID) {
                    return
                }
            }
        }
        Keys.post(up ? .illuminationUp : .illuminationDown)
    }
}

// MARK: - Haptics

enum Haptics {
    static func tick(_ strength: HapticStrength) {
        let pattern: NSHapticFeedbackManager.FeedbackPattern
        switch strength {
        case .off: return
        case .light: pattern = .alignment
        case .medium: pattern = .generic
        case .strong: pattern = .levelChange
        }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }
}

// MARK: - Pointer hold

final class PointerHold {
    static let shared = PointerHold()
    private(set) var held = false

    func hold() {
        guard !held else { return }
        held = true
        CGAssociateMouseAndMouseCursorPosition(0)
    }

    /// Always safe to call; re-associates the cursor unconditionally.
    func release() {
        held = false
        CGAssociateMouseAndMouseCursorPosition(1)
    }
}

// MARK: - Corner actions

enum CornerActions {
    private static let missionControlApp = "/System/Applications/Mission Control.app"
    private static let missionControlBinary = "/System/Applications/Mission Control.app/Contents/MacOS/Mission Control"

    static func run(_ action: CornerAction) {
        switch action {
        case .none: break
        case .mute: Keys.post(.mute)
        case .playPause: Keys.post(.play)
        case .nextTrack: Keys.post(.next)
        case .missionControl:
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: missionControlApp),
                                               configuration: NSWorkspace.OpenConfiguration())
        case .showDesktop: launch(missionControlBinary, ["1"])
        case .appExpose: launch(missionControlBinary, ["2"])
        case .lockScreen: Keys.chord(12, flags: [.maskControl, .maskCommand]) // Ctrl+Cmd+Q
        case .screenshot: Keys.chord(20, flags: [.maskCommand, .maskShift])   // Cmd+Shift+3
        case .sleepDisplay: launch("/usr/bin/pmset", ["displaysleepnow"])
        }
    }

    private static func launch(_ path: String, _ args: [String]) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        p.standardOutput = nil
        p.standardError = nil
        do { try p.run() } catch { NSLog("EdgeControls: failed to launch \(path): \(error)") }
    }
}
