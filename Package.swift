// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Scrobblemaxx",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
    ],
    products: [
        .library(name: "ScrobblemaxxCore", targets: ["ScrobblemaxxCore"]),
    ],
    targets: [
        .target(
            name: "ScrobblemaxxCore",
            path: "Sources/ScrobblemaxxCore"
        ),
        .executableTarget(
            name: "Scrobblemaxx",
            dependencies: ["ScrobblemaxxCore"],
            path: "Sources/Scrobblemaxx"
        ),
        .testTarget(
            name: "ScrobblemaxxCoreTests",
            dependencies: ["ScrobblemaxxCore"],
            path: "Tests/ScrobblemaxxCoreTests"
        ),
    ]
)
