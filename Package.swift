// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OMRCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "OMRCore", targets: ["OMRCore"])
    ],
    targets: [
        .target(name: "OMRCore"),
        .testTarget(
            name: "OMRCoreTests",
            dependencies: ["OMRCore"],
            resources: [.copy("Fixtures")]
        ),
        .executableTarget(
            name: "OMRProbe",
            dependencies: ["OMRCore"]
        )
    ]
)
