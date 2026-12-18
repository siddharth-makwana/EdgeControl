import Foundation
import ApplicationServices

/// Minimal diagnostic log at ~/Library/Logs/EdgeControls.log
enum Log {
    static let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/EdgeControls.log")
    private static let queue = DispatchQueue(label: "edgecontrols.log")
    static var frames = 0
    static var lastContact = "none"

    static func write(_ s: String) {
        let line = "\(Date()) \(s)\n"
        queue.async {
            if let h = try? FileHandle(forWritingTo: url) {
                h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); try? h.close()
            } else {
                try? line.write(to: url, atomically: true, encoding: .utf8)
            }
        }
    }

    static func startHeartbeat() {
        try? "".write(to: url, atomically: true, encoding: .utf8)
        Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in
            write("heartbeat trusted=\(AXIsProcessTrusted()) frames=\(frames) last=\(lastContact)")
            frames = 0
        }
    }
}
