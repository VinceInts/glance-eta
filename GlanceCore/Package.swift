// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GlanceCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "GlanceCore", targets: ["GlanceCore"])],
    targets: [
        .target(name: "GlanceCore"),
        .testTarget(name: "GlanceCoreTests", dependencies: ["GlanceCore"]),
    ]
)
