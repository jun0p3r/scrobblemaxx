// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ScrobblemaxxCore",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
    ],
    products: [
        .library(name: "ScrobblemaxxCore", targets: ["ScrobblemaxxCore"]),
    ],
    targets: [
        .target(name: "ScrobblemaxxCore"),
        .testTarget(
            name: "ScrobblemaxxCoreTests",
            dependencies: ["ScrobblemaxxCore"]
        ),
    ]
)
