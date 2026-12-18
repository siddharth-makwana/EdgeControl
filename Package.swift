// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "EdgeControls",
    platforms: [.macOS(.v13)],
    targets: [
        .target(
            name: "CMultitouch",
            path: "Sources/CMultitouch"
        ),
        .executableTarget(
            name: "EdgeControls",
            dependencies: ["CMultitouch"],
            path: "Sources/EdgeControls",
            linkerSettings: [
                .unsafeFlags(["-F/System/Library/PrivateFrameworks"]),
                .linkedFramework("MultitouchSupport")
            ]
        )
    ],
    swiftLanguageVersions: [.v5]
)
