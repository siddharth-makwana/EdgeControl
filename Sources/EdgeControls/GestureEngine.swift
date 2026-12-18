import Foundation

/// One finger contact, normalized: x left->right, y bottom->top, both 0...1.
struct TouchPoint: Equatable {
    var id: Int32
    var x: Double
    var y: Double
}

struct EngineConfig {
    var edgeWidth: Double = 0.07
    var sensitivity: Double = 1.0
    var swapSides: Bool = false
    var activeArea: ActiveArea = .whole
    var bottomDoubleTapPlayPause: Bool = false
    /// Fine control: four times as many steps per distance.
    var precise: Bool = false
    /// False when a required modifier key is not held; checked at touch-down.
    var allowed: Bool = true
}

enum EngineEvent: Equatable {
    case step(SlideControl, up: Bool)
    case corner(Corner)
    case skipTrack(next: Bool)
    case playPause
    /// A slide (or fired bottom swipe) is in progress: the pointer may be held.
    case slideBegan
    case slideEnded
}

/// Pure single-finger gesture recognizer. Feed it one frame at a time.
final class GestureEngine {
    static let tapMaxDuration = 0.25
    static let tapMaxMovement = 0.03
    static let doubleTapWindow = 0.4
    static let slideStartMovement = 0.02
    static let swipeDistance = 0.25
    static let stepsPerSweep = 16.0

    private enum Edge { case left, right, top, bottom }
    private enum Phase { case idle, tracking, ignored }

    private struct Track {
        var startX: Double, startY: Double
        var lastX: Double, lastY: Double
        var downTime: Double
        var corner: Corner?
        var sideEdge: Edge?        // left / right, already filtered by the active area
        var horizontalEdge: Edge?  // top / bottom
        var tapZone: String?
        var tapValid = true
        var committed: Edge?
        var anchor = 0.0
        var swipeFired = false
    }

    private var phase: Phase = .idle
    private var track: Track?
    private var holding = false
    private var lastTap: (zone: String, time: Double)?

    var isIdle: Bool { phase == .idle && !holding }

    func reset() -> [EngineEvent] {
        var out: [EngineEvent] = []
        endHold(&out)
        phase = .idle
        track = nil
        lastTap = nil
        return out
    }

    func process(contacts: [TouchPoint], time: Double, config: EngineConfig) -> [EngineEvent] {
        var out: [EngineEvent] = []

        if contacts.count > 1 {
            // Multi-finger: cancel everything until all fingers lift.
            endHold(&out)
            track = nil
            lastTap = nil
            phase = .ignored
            return out
        }

        switch phase {
        case .ignored:
            if contacts.isEmpty { phase = .idle }
        case .idle:
            if let c = contacts.first { begin(c, time: time, config: config) }
        case .tracking:
            if let c = contacts.first {
                update(c, time: time, config: config, out: &out)
            } else {
                finish(time: time, config: config, out: &out)
            }
        }
        return out
    }

    // MARK: - Phases

    private func begin(_ c: TouchPoint, time: Double, config: EngineConfig) {
        guard config.allowed else { phase = .ignored; return }
        let w = config.edgeWidth
        let x = c.x, y = c.y

        var corner: Corner?
        let nearLeft = x < 2 * w, nearRight = x > 1 - 2 * w
        let nearBottom = y < 2 * w, nearTop = y > 1 - 2 * w
        if nearTop && nearLeft { corner = .topLeft }
        else if nearTop && nearRight { corner = .topRight }
        else if nearBottom && nearLeft { corner = .bottomLeft }
        else if nearBottom && nearRight { corner = .bottomRight }

        var side: Edge?
        if y <= config.activeArea.maxY {
            if x > 1 - w { side = .right } else if x < w { side = .left }
        }
        var horizontal: Edge?
        if y > 1 - w { horizontal = .top } else if y < w { horizontal = .bottom }

        var zone: String?
        if let corner = corner {
            zone = "corner:\(corner.rawValue)"
        } else if horizontal == .bottom && config.bottomDoubleTapPlayPause {
            zone = "bottom"
        }

        guard corner != nil || side != nil || horizontal != nil else {
            phase = .ignored
            return
        }
        phase = .tracking
        track = Track(startX: x, startY: y, lastX: x, lastY: y, downTime: time,
                      corner: corner, sideEdge: side, horizontalEdge: horizontal,
                      tapZone: zone)
    }

    private func update(_ c: TouchPoint, time: Double, config: EngineConfig, out: inout [EngineEvent]) {
        guard var t = track else { phase = .ignored; return }
        t.lastX = c.x
        t.lastY = c.y
        let dx = c.x - t.startX, dy = c.y - t.startY
        if (dx * dx + dy * dy).squareRoot() > Self.tapMaxMovement || time - t.downTime > Self.tapMaxDuration {
            t.tapValid = false
        }

        // Decide whether this gesture becomes a slide.
        if t.committed == nil {
            let vertical = abs(dy) >= abs(dx)
            let move = vertical ? abs(dy) : abs(dx)
            // A corner touch must first exceed the tap threshold before it may become a slide.
            let needed = t.corner != nil ? max(Self.slideStartMovement, Self.tapMaxMovement) : Self.slideStartMovement
            if move >= needed && (t.corner == nil || move > Self.tapMaxMovement) {
                let edge = vertical ? t.sideEdge : t.horizontalEdge
                if let edge = edge {
                    t.committed = edge
                    t.tapValid = false
                    t.anchor = vertical ? t.startY : t.startX
                    if edge != .bottom { beginHold(&out) }
                }
            }
        }

        if let edge = t.committed {
            switch edge {
            case .left, .right, .top:
                let pos = (edge == .top) ? c.x : c.y
                let stepDist = 1.0 / (Self.stepsPerSweep * config.sensitivity * (config.precise && edge != .top ? 4.0 : 1.0))
                let control = control(for: edge, swap: config.swapSides)
                while abs(pos - t.anchor) >= stepDist {
                    let up = pos > t.anchor
                    out.append(.step(control, up: up))
                    t.anchor += up ? stepDist : -stepDist
                }
            case .bottom:
                if !t.swipeFired && abs(dx) >= Self.swipeDistance {
                    t.swipeFired = true
                    out.append(.skipTrack(next: dx > 0))
                    beginHold(&out)
                }
            }
        }
        track = t
    }

    private func finish(time: Double, config: EngineConfig, out: inout [EngineEvent]) {
        endHold(&out)
        if let t = track, t.tapValid, time - t.downTime <= Self.tapMaxDuration, let zone = t.tapZone {
            if let prev = lastTap, prev.zone == zone, time - prev.time <= Self.doubleTapWindow {
                lastTap = nil
                if let corner = t.corner {
                    out.append(.corner(corner))
                } else if config.bottomDoubleTapPlayPause {
                    out.append(.playPause)
                }
            } else {
                lastTap = (zone, time)
            }
        } else {
            // A non-tap touch breaks any pending double-tap sequence.
            lastTap = nil
        }
        track = nil
        phase = .idle
    }

    // MARK: - Helpers

    private func control(for edge: Edge, swap: Bool) -> SlideControl {
        switch edge {
        case .right: return swap ? .brightness : .volume
        case .left: return swap ? .volume : .brightness
        default: return .keyboardBacklight
        }
    }

    private func beginHold(_ out: inout [EngineEvent]) {
        if !holding { holding = true; out.append(.slideBegan) }
    }

    private func endHold(_ out: inout [EngineEvent]) {
        if holding { holding = false; out.append(.slideEnded) }
    }
}
