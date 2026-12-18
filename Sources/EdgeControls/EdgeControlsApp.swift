import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AccessibilityMonitor.shared.start()
        TouchManager.shared.start()
        atexit { CGAssociateMouseAndMouseCursorPosition(1) }
    }

    func applicationWillTerminate(_ notification: Notification) {
        TouchManager.shared.stop()
        PointerHold.shared.release()
    }
}

struct EdgeControlsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra("EdgeControls", systemImage: "hand.tap") {
            PanelView()
        }
        .menuBarExtraStyle(.window)
    }
}
