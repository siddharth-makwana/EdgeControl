import Foundation

if CommandLine.arguments.contains("--selftest") {
    exit(SelfTest.run())
}
EdgeControlsApp.main()
