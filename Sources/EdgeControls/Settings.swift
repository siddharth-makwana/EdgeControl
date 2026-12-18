import Foundation
import ServiceManagement

final class Settings: ObservableObject {
    static let shared = Settings()

    private let defaults = UserDefaults.standard
    private var applyingLogin = false

    @Published var enabled: Bool { didSet { defaults.set(enabled, forKey: "enabled") } }
    @Published var edgeWidth: Double {
        didSet { defaults.set(edgeWidth, forKey: "edgeWidth") }
    }
    @Published var sensitivity: Double {
        didSet { defaults.set(sensitivity, forKey: "sensitivity") }
    }
    @Published var haptic: HapticStrength { didSet { defaults.set(haptic.rawValue, forKey: "haptic") } }
    @Published var preciseSliding: Bool { didSet { defaults.set(preciseSliding, forKey: "preciseSliding") } }
    @Published var pointerHold: Bool { didSet { defaults.set(pointerHold, forKey: "pointerHold") } }
    @Published var swapSides: Bool { didSet { defaults.set(swapSides, forKey: "swapSides") } }
    @Published var activeArea: ActiveArea { didSet { defaults.set(activeArea.rawValue, forKey: "activeArea") } }
    @Published var requireKey: RequiredKey { didSet { defaults.set(requireKey.rawValue, forKey: "requireKey") } }
    @Published var bottomDoubleTapPlayPause: Bool {
        didSet { defaults.set(bottomDoubleTapPlayPause, forKey: "bottomDoubleTapPlayPause") }
    }
    @Published var topLeftAction: CornerAction { didSet { defaults.set(topLeftAction.rawValue, forKey: "topLeftAction") } }
    @Published var topRightAction: CornerAction { didSet { defaults.set(topRightAction.rawValue, forKey: "topRightAction") } }
    @Published var bottomLeftAction: CornerAction { didSet { defaults.set(bottomLeftAction.rawValue, forKey: "bottomLeftAction") } }
    @Published var bottomRightAction: CornerAction { didSet { defaults.set(bottomRightAction.rawValue, forKey: "bottomRightAction") } }

    @Published var openAtLogin: Bool {
        didSet {
            guard !applyingLogin else { return }
            applyingLogin = true
            defer { applyingLogin = false }
            do {
                if openAtLogin {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                loginError = nil
            } catch {
                loginError = error.localizedDescription
                openAtLogin = (SMAppService.mainApp.status == .enabled)
            }
        }
    }
    @Published var loginError: String?

    private init() {
        let d = UserDefaults.standard
        d.register(defaults: [
            "enabled": true,
            "edgeWidth": 0.07,
            "sensitivity": 1.0,
            "haptic": HapticStrength.medium.rawValue,
            "preciseSliding": false,
            "pointerHold": true,
            "swapSides": false,
            "activeArea": ActiveArea.whole.rawValue,
            "requireKey": RequiredKey.none.rawValue,
            "bottomDoubleTapPlayPause": false,
            "topLeftAction": CornerAction.missionControl.rawValue,
            "topRightAction": CornerAction.mute.rawValue,
            "bottomLeftAction": CornerAction.none.rawValue,
            "bottomRightAction": CornerAction.none.rawValue,
        ])
        enabled = d.bool(forKey: "enabled")
        edgeWidth = min(max(d.double(forKey: "edgeWidth"), 0.03), 0.15)
        sensitivity = min(max(d.double(forKey: "sensitivity"), 0.5), 2.0)
        haptic = HapticStrength(rawValue: d.string(forKey: "haptic") ?? "") ?? .medium
        preciseSliding = d.bool(forKey: "preciseSliding")
        pointerHold = d.bool(forKey: "pointerHold")
        swapSides = d.bool(forKey: "swapSides")
        activeArea = ActiveArea(rawValue: d.string(forKey: "activeArea") ?? "") ?? .whole
        requireKey = RequiredKey(rawValue: d.string(forKey: "requireKey") ?? "") ?? .none
        bottomDoubleTapPlayPause = d.bool(forKey: "bottomDoubleTapPlayPause")
        topLeftAction = CornerAction(rawValue: d.string(forKey: "topLeftAction") ?? "") ?? .missionControl
        topRightAction = CornerAction(rawValue: d.string(forKey: "topRightAction") ?? "") ?? .mute
        bottomLeftAction = CornerAction(rawValue: d.string(forKey: "bottomLeftAction") ?? "") ?? .none
        bottomRightAction = CornerAction(rawValue: d.string(forKey: "bottomRightAction") ?? "") ?? .none
        openAtLogin = (SMAppService.mainApp.status == .enabled)
    }

    func action(for corner: Corner) -> CornerAction {
        switch corner {
        case .topLeft: return topLeftAction
        case .topRight: return topRightAction
        case .bottomLeft: return bottomLeftAction
        case .bottomRight: return bottomRightAction
        }
    }

    func engineConfig(precise: Bool, allowed: Bool) -> EngineConfig {
        EngineConfig(edgeWidth: edgeWidth,
                     sensitivity: sensitivity,
                     swapSides: swapSides,
                     activeArea: activeArea,
                     bottomDoubleTapPlayPause: bottomDoubleTapPlayPause,
                     precise: precise,
                     allowed: allowed)
    }
}
