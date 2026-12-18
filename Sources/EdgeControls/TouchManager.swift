import AppKit
import CMultitouch
import Combine

/// Receives raw multitouch frames, runs the gesture engine, performs actions.
final class TouchManager {
    static let shared = TouchManager()

    private let settings = Settings.shared
    private let engine = GestureEngine()
    private var devices: CFArray?
    private var started = false
    private var cancellables = Set<AnyCancellable>()

    /// Frames arrive on a private thread; contacts are copied and delivered on main.
    fileprivate static func receive(_ contacts: [TouchPoint], time: Double) {
        DispatchQueue.main.async {
            TouchManager.shared.handle(contacts: contacts, time: time)
        }
    }

    func start() {
        guard !started else { return }
        started = true
        Log.startHeartbeat()
        restart()
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            // Devices need a moment after wake before they can be re-enumerated.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { self?.restart() }
        }
        settings.$enabled.sink { [weak self] on in
            if !on { DispatchQueue.main.async { self?.resetEngine() } }
        }.store(in: &cancellables)
    }

    func stop() {
        stopDevices()
        resetEngine()
        PointerHold.shared.release()
    }

    /// Re-enumerates all multitouch devices and starts them.
    func restart() {
        stopDevices()
        resetEngine()
        guard let unmanaged = MTDeviceCreateList() else { return }
        let list = unmanaged.takeRetainedValue() as CFArray
        devices = list
        Log.write("restart: devices=\(CFArrayGetCount(list))")
        for i in 0..<CFArrayGetCount(list) {
            guard let dev = CFArrayGetValueAtIndex(list, i) else { continue }
            let ref = UnsafeMutableRawPointer(mutating: dev)
            MTRegisterContactFrameCallback(ref, touchFrameCallback)
            MTDeviceStart(ref, 0)
        }
    }

    private func stopDevices() {
        guard let list = devices else { return }
        for i in 0..<CFArrayGetCount(list) {
            guard let dev = CFArrayGetValueAtIndex(list, i) else { continue }
            let ref = UnsafeMutableRawPointer(mutating: dev)
            MTUnregisterContactFrameCallback(ref, touchFrameCallback)
            MTDeviceStop(ref)
        }
        devices = nil
    }

    private func resetEngine() {
        perform(engine.reset())
    }

    // MARK: - Main-thread frame handling

    private func handle(contacts: [TouchPoint], time: Double) {
        Log.frames += 1
        if let c = contacts.first { Log.lastContact = String(format: "n=%d x=%.2f y=%.2f", contacts.count, c.x, c.y) }
        guard settings.enabled else {
            if !engine.isIdle { resetEngine() }
            return
        }
        let flags = CGEventSource.flagsState(.combinedSessionState)
        let precisePressed = flags.contains(.maskShift) && flags.contains(.maskAlternate)
        let allowed: Bool
        switch settings.requireKey {
        case .none: allowed = true
        case .fn: allowed = flags.contains(.maskSecondaryFn)
        case .option: allowed = flags.contains(.maskAlternate)
        }
        let config = settings.engineConfig(precise: settings.preciseSliding || precisePressed, allowed: allowed)
        perform(engine.process(contacts: contacts, time: time, config: config), precise: config.precise)
    }

    private func perform(_ events: [EngineEvent], precise: Bool = false) {
        for event in events {
            Log.write("event \(event)")
            switch event {
            case .slideBegan:
                if settings.pointerHold { PointerHold.shared.hold() }
            case .slideEnded:
                PointerHold.shared.release()
            case .step(let control, let up):
                switch control {
                case .volume: Keys.post(up ? .soundUp : .soundDown, precise: precise)
                case .brightness: Keys.post(up ? .brightnessUp : .brightnessDown, precise: precise)
                case .keyboardBacklight: KeyboardBacklight.shared.step(up: up)
                }
                Haptics.tick(settings.haptic)
            case .corner(let corner):
                let action = settings.action(for: corner)
                if action != .none {
                    CornerActions.run(action)
                    Haptics.tick(settings.haptic)
                }
            case .skipTrack(let next):
                Keys.post(next ? .next : .previous)
                Haptics.tick(settings.haptic)
            case .playPause:
                Keys.post(.play)
                Haptics.tick(settings.haptic)
            }
        }
    }
}

/// C callback: runs on the multitouch thread. Copies contacts, hops to main.
private let touchFrameCallback: MTContactCallbackFunction = { _, touches, count, timestamp, _ in
    var points: [TouchPoint] = []
    if let touches = touches, count > 0 {
        for i in 0..<Int(count) {
            let t = touches[i]
            // 3 = make touch, 4 = touching; hovering / leaving states are not contacts.
            guard t.state == 3 || t.state == 4 else { continue }
            points.append(TouchPoint(id: t.identifier,
                                     x: Double(t.normalized.position.x),
                                     y: Double(t.normalized.position.y)))
        }
    }
    TouchManager.receive(points, time: timestamp)
    return 0
}
