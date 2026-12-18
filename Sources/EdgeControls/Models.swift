import Foundation

enum Corner: String, CaseIterable, Identifiable {
    case topLeft, topRight, bottomLeft, bottomRight
    var id: String { rawValue }
    var title: String {
        switch self {
        case .topLeft: return "Top left"
        case .topRight: return "Top right"
        case .bottomLeft: return "Bottom left"
        case .bottomRight: return "Bottom right"
        }
    }
}

enum CornerAction: String, CaseIterable, Identifiable {
    case none, mute, playPause, nextTrack, missionControl, appExpose
    case showDesktop, lockScreen, screenshot, sleepDisplay
    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return "None"
        case .mute: return "Mute"
        case .playPause: return "Play/Pause"
        case .nextTrack: return "Next Track"
        case .missionControl: return "Mission Control"
        case .appExpose: return "App Exposé"
        case .showDesktop: return "Show Desktop"
        case .lockScreen: return "Lock Screen"
        case .screenshot: return "Screenshot"
        case .sleepDisplay: return "Sleep Display"
        }
    }
}

enum SlideControl: Equatable {
    case volume, brightness, keyboardBacklight
}

enum HapticStrength: String, CaseIterable, Identifiable {
    case off, light, medium, strong
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum ActiveArea: String, CaseIterable, Identifiable {
    case whole, threeQuarters, half, quarter
    var id: String { rawValue }
    var title: String {
        switch self {
        case .whole: return "Whole edge"
        case .threeQuarters: return "Bottom three quarters"
        case .half: return "Bottom half"
        case .quarter: return "Bottom quarter"
        }
    }
    /// Highest y (0 = bottom, 1 = top) at which a side-edge slide may start.
    var maxY: Double {
        switch self {
        case .whole: return 1.0
        case .threeQuarters: return 0.75
        case .half: return 0.5
        case .quarter: return 0.25
        }
    }
}

enum RequiredKey: String, CaseIterable, Identifiable {
    case none, fn, option
    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return "None"
        case .fn: return "Fn"
        case .option: return "Option"
        }
    }
}
