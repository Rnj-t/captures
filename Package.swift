// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Captures",
    platforms: [.macOS(.v26)],
    targets: [
        // Règles sans interface, faciles à tester.
        .target(name: "CapturesCoeur"),
        .executableTarget(name: "Captures", dependencies: ["CapturesCoeur"]),
        .testTarget(name: "CapturesCoeurTests", dependencies: ["CapturesCoeur"]),
        .testTarget(name: "CapturesTests", dependencies: ["Captures"]),
    ]
)
