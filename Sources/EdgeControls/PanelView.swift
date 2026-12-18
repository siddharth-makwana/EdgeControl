import SwiftUI

struct PanelView: View {
    @ObservedObject var settings = Settings.shared
    @ObservedObject var accessibility = AccessibilityMonitor.shared
    @State private var tab = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !accessibility.trusted {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Accessibility access is needed to send media keys and shortcuts.")
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Open Accessibility Settings") { accessibility.openSettings() }
                    }
                }
            }

            Picker("", selection: $tab) {
                Text("Controls").tag(0)
                Text("Options").tag(1)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if tab == 0 { controlsTab } else { optionsTab }
        }
        .padding(14)
        .frame(width: 320)
    }

    private var controlsTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Enable edge controls", isOn: $settings.enabled)

            Picker("Haptics", selection: $settings.haptic) {
                ForEach(HapticStrength.allCases) { Text($0.title).tag($0) }
            }

            Divider()
            Text("Double-tap a corner").font(.headline)
            cornerPicker(.topLeft, $settings.topLeftAction)
            cornerPicker(.topRight, $settings.topRightAction)
            cornerPicker(.bottomLeft, $settings.bottomLeftAction)
            cornerPicker(.bottomRight, $settings.bottomRightAction)

            Toggle("Double-tap bottom edge for Play/Pause", isOn: $settings.bottomDoubleTapPlayPause)

            Divider()
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Sensitivity")
                    Spacer()
                    Text(String(format: "%.1f×", settings.sensitivity)).foregroundStyle(.secondary)
                }
                Slider(value: $settings.sensitivity, in: 0.5...2.0)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Edge width")
                    Spacer()
                    Text(String(format: "%.0f%%", settings.edgeWidth * 100)).foregroundStyle(.secondary)
                }
                Slider(value: $settings.edgeWidth, in: 0.03...0.15)
            }
        }
    }

    private func cornerPicker(_ corner: Corner, _ binding: Binding<CornerAction>) -> some View {
        Picker(corner.title, selection: binding) {
            ForEach(CornerAction.allCases) { Text($0.title).tag($0) }
        }
    }

    private var optionsTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Swap sides (brightness right, volume left)", isOn: $settings.swapSides)

            Picker("Active area", selection: $settings.activeArea) {
                ForEach(ActiveArea.allCases) { Text($0.title).tag($0) }
            }
            Picker("Require key", selection: $settings.requireKey) {
                ForEach(RequiredKey.allCases) { Text($0.title).tag($0) }
            }

            Toggle("Hold pointer while sliding", isOn: $settings.pointerHold)
            Toggle("Precise sliding", isOn: $settings.preciseSliding)
            Toggle("Open at login", isOn: $settings.openAtLogin)
            if let err = settings.loginError {
                Text(err).font(.caption).foregroundStyle(.red)
            }

            Divider()
            HStack {
                Button("Restart touch listener") { TouchManager.shared.restart() }
                Spacer()
                Button("Quit") {
                    TouchManager.shared.stop()
                    NSApp.terminate(nil)
                }
            }
        }
    }
}
