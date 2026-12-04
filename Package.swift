// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PocketPulse",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "PocketPulse", targets: ["PocketPulse"])
    ],
    targets: [
        .executableTarget(
            name: "PocketPulse",
            path: "Sources/PocketPulse"
        )
    ]
)
