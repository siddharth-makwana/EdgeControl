import Foundation
import CMultitouch

/// `EdgeControls --selftest`: feeds synthetic frames to the gesture engine.
enum SelfTest {
    private static var failures = 0

    private static func check(_ ok: Bool, _ name: String) {
        print((ok ? "PASS  " : "FAIL  ") + name)
        if !ok { failures += 1 }
    }

    private static func finger(_ x: Double, _ y: Double, id: Int32 = 1) -> TouchPoint {
        TouchPoint(id: id, x: x, y: y)
    }

    /// Runs a one-finger path, then lifts. Returns all events.
    private static func drag(_ e: GestureEngine, _ path: [(Double, Double)], start: Double = 0,
                             dt: Double = 0.01, config: EngineConfig = EngineConfig()) -> [EngineEvent] {
        var out: [EngineEvent] = []
        var t = start
        for p in path {
            out += e.process(contacts: [finger(p.0, p.1)], time: t, config: config)
            t += dt
        }
        out += e.process(contacts: [], time: t, config: config)
        return out
    }

    private static func line(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, n: Int = 40) -> [(Double, Double)] {
        (0...n).map { i in
            let f = Double(i) / Double(n)
            return (x0 + (x1 - x0) * f, y0 + (y1 - y0) * f)
        }
    }

    static func run() -> Int32 {
        check(MemoryLayout<MTTouch>.size == 96, "MTTouch layout is 96 bytes")

        // 1. Right-edge upward slide -> volume up steps (0.4 travel / 0.0625 = 6 steps).
        do {
            let e = GestureEngine()
            let ev = drag(e, line(0.97, 0.3, 0.97, 0.7))
            let steps = ev.filter { $0 == .step(.volume, up: true) }.count
            let others = ev.filter { if case .step(let c, _) = $0 { return c != .volume }; return false }
            check(steps == 6, "right-edge up slide gives 6 volume-up steps (got \(steps))")
            check(others.isEmpty, "right-edge slide gives only volume steps")
            check(ev.first == .slideBegan && ev.last == .slideEnded, "slide begins and ends (pointer hold bracket)")
        }
        // Down slide, swap sides, sensitivity, precise.
        do {
            let down = drag(GestureEngine(), line(0.97, 0.7, 0.97, 0.3))
            check(down.contains(.step(.volume, up: false)) && !down.contains(.step(.volume, up: true)),
                  "right-edge down slide gives volume-down steps")
            var cfg = EngineConfig(); cfg.swapSides = true
            let swapped = drag(GestureEngine(), line(0.97, 0.3, 0.97, 0.7), config: cfg)
            check(swapped.contains(.step(.brightness, up: true)), "swapSides: right edge controls brightness")
            var p = EngineConfig(); p.precise = true
            let n = drag(GestureEngine(), line(0.97, 0.3, 0.97, 0.7), config: p).filter { $0 == .step(.volume, up: true) }.count
            check(n == 25, "precise gives 4x steps (got \(n), expected 25)")
        }
        // Left edge = brightness, top edge = keyboard backlight.
        do {
            let l = drag(GestureEngine(), line(0.02, 0.3, 0.02, 0.7))
            check(l.contains(.step(.brightness, up: true)), "left-edge up slide gives brightness up")
            let t = drag(GestureEngine(), line(0.3, 0.98, 0.7, 0.98))
            check(t.contains(.step(.keyboardBacklight, up: true)), "top-edge right slide gives backlight up")
        }
        // Active area: a slide starting above the allowed region does nothing.
        do {
            var cfg = EngineConfig(); cfg.activeArea = .half
            let ev = drag(GestureEngine(), line(0.97, 0.8, 0.97, 0.55), config: cfg)
            check(ev.isEmpty, "activeArea=half ignores a slide that starts in the upper half")
        }
        // Bottom swipe fires once.
        do {
            let r = drag(GestureEngine(), line(0.3, 0.02, 0.8, 0.02))
            check(r.filter { $0 == .skipTrack(next: true) }.count == 1, "bottom swipe right fires next track once")
            let l = drag(GestureEngine(), line(0.8, 0.02, 0.3, 0.02))
            check(l.filter { $0 == .skipTrack(next: false) }.count == 1, "bottom swipe left fires previous track once")
            let short = drag(GestureEngine(), line(0.4, 0.02, 0.55, 0.02))
            check(short.isEmpty, "short bottom swipe does nothing")
        }
        // 2. Touch starting mid-pad yields nothing, even when it slides into an edge.
        do {
            let e = GestureEngine()
            let a = drag(e, line(0.5, 0.2, 0.5, 0.9))
            let b = drag(e, line(0.5, 0.5, 0.99, 0.5))
            check(a.isEmpty && b.isEmpty, "mid-pad touches (including drift into the edge) yield nothing")
        }
        // 3. Two quick corner taps -> exactly one corner action.
        do {
            let e = GestureEngine()
            let cfg = EngineConfig()
            var ev = e.process(contacts: [finger(0.97, 0.97)], time: 0.00, config: cfg)
            ev += e.process(contacts: [], time: 0.10, config: cfg)
            check(ev.isEmpty, "single corner tap yields nothing yet")
            ev += e.process(contacts: [finger(0.97, 0.97)], time: 0.20, config: cfg)
            ev += e.process(contacts: [], time: 0.30, config: cfg)
            check(ev == [.corner(.topRight)], "two quick top-right taps yield one corner action (got \(ev))")
            let again = e.process(contacts: [finger(0.97, 0.97)], time: 0.35, config: cfg)
                + e.process(contacts: [], time: 0.40, config: cfg)
            check(again.isEmpty, "third tap does not fire again")
        }
        do {
            let e = GestureEngine(); let cfg = EngineConfig()
            var ev = e.process(contacts: [finger(0.03, 0.97)], time: 0, config: cfg)
            ev += e.process(contacts: [], time: 0.1, config: cfg)
            ev += e.process(contacts: [finger(0.97, 0.97)], time: 0.2, config: cfg)
            ev += e.process(contacts: [], time: 0.3, config: cfg)
            check(ev.isEmpty, "taps in different corners do not combine")
            var slow = e.process(contacts: [finger(0.97, 0.03)], time: 5.0, config: cfg)
            slow += e.process(contacts: [], time: 5.5, config: cfg)
            slow += e.process(contacts: [finger(0.97, 0.03)], time: 5.6, config: cfg)
            slow += e.process(contacts: [], time: 5.7, config: cfg)
            check(slow.isEmpty, "a slow (0.5 s) touch is not a tap")
        }
        // Corner taps that drift a little (< 0.03) are still taps.
        do {
            let e = GestureEngine(); let cfg = EngineConfig()
            var ev = e.process(contacts: [finger(0.97, 0.97)], time: 0.00, config: cfg)
            ev += e.process(contacts: [finger(0.97, 0.955)], time: 0.05, config: cfg)
            ev += e.process(contacts: [finger(0.97, 0.945)], time: 0.08, config: cfg)
            ev += e.process(contacts: [], time: 0.10, config: cfg)
            ev += e.process(contacts: [finger(0.97, 0.97)], time: 0.20, config: cfg)
            ev += e.process(contacts: [finger(0.97, 0.945)], time: 0.25, config: cfg)
            ev += e.process(contacts: [], time: 0.30, config: cfg)
            check(ev == [.corner(.topRight)], "drifting (0.025) corner taps still yield exactly one corner action (got \(ev))")
        }
        // Precise mode does not change the backlight step density.
        do {
            var p = EngineConfig(); p.precise = true
            let n = drag(GestureEngine(), line(0.3, 0.98, 0.7, 0.98), config: p).filter { $0 == .step(.keyboardBacklight, up: true) }.count
            check(n == 6, "precise mode leaves backlight step density unchanged (got \(n))")
        }
        // Corner touch that moves falls through to an edge slide.
        do {
            let ev = drag(GestureEngine(), line(0.97, 0.97, 0.97, 0.55))
            check(ev.contains(.step(.volume, up: false)), "corner touch that moves vertically becomes a right-edge slide")
        }
        // Bottom double tap play/pause (optional setting).
        do {
            var cfg = EngineConfig(); cfg.bottomDoubleTapPlayPause = true
            let e = GestureEngine()
            var ev = e.process(contacts: [finger(0.5, 0.02)], time: 0, config: cfg)
            ev += e.process(contacts: [], time: 0.1, config: cfg)
            ev += e.process(contacts: [finger(0.5, 0.02)], time: 0.2, config: cfg)
            ev += e.process(contacts: [], time: 0.3, config: cfg)
            check(ev == [.playPause], "bottom double tap gives play/pause when enabled")
            let off = GestureEngine()
            let c2 = EngineConfig()
            var ev2 = off.process(contacts: [finger(0.5, 0.02)], time: 0, config: c2)
            ev2 += off.process(contacts: [], time: 0.1, config: c2)
            ev2 += off.process(contacts: [finger(0.5, 0.02)], time: 0.2, config: c2)
            ev2 += off.process(contacts: [], time: 0.3, config: c2)
            check(ev2.isEmpty, "bottom double tap does nothing when disabled")
        }
        // Resting finger near the edge (tiny movement) does nothing.
        do {
            let ev = drag(GestureEngine(), line(0.97, 0.5, 0.97, 0.515, n: 10))
            check(ev.isEmpty, "tiny movement near the edge does nothing")
        }
        // Required key not held -> nothing.
        do {
            var cfg = EngineConfig(); cfg.allowed = false
            let ev = drag(GestureEngine(), line(0.97, 0.3, 0.97, 0.7), config: cfg)
            check(ev.isEmpty, "requireKey not held yields nothing")
        }
        // 4. Two-finger frames yield nothing.
        do {
            let e = GestureEngine(); let cfg = EngineConfig()
            var ev: [EngineEvent] = []
            for i in 0...30 {
                let y = 0.3 + 0.4 * Double(i) / 30
                ev += e.process(contacts: [finger(0.97, y, id: 1), finger(0.5, y, id: 2)], time: Double(i) * 0.01, config: cfg)
            }
            ev += e.process(contacts: [], time: 1, config: cfg)
            check(ev.isEmpty, "two-finger frames yield nothing")

            // Second finger joins mid-slide: slide ends, nothing more until all lift.
            let e2 = GestureEngine()
            var out: [EngineEvent] = []
            for i in 0...10 {
                out += e2.process(contacts: [finger(0.97, 0.3 + 0.03 * Double(i))], time: Double(i) * 0.01, config: cfg)
            }
            let before = out.count
            out += e2.process(contacts: [finger(0.97, 0.6), finger(0.5, 0.5, id: 2)], time: 0.2, config: cfg)
            check(out.last == .slideEnded && out.count == before + 1, "second finger cancels an active slide")
            var after = e2.process(contacts: [finger(0.97, 0.8)], time: 0.3, config: cfg)
            after += e2.process(contacts: [], time: 0.4, config: cfg)
            check(after.isEmpty, "no gesture resumes until all fingers lift")
            var fresh = drag(e2, line(0.97, 0.3, 0.97, 0.7), start: 1.0)
            fresh = fresh.filter { $0 == .step(.volume, up: true) }
            check(fresh.count == 6, "a new gesture works after all fingers lift")
        }

        print(failures == 0 ? "ALL SELFTESTS PASSED" : "\(failures) SELFTEST FAILURE(S)")
        return failures == 0 ? 0 : 1
    }
}
