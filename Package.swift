// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Glance",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Glance", targets: ["Glance"])],
    targets: [
        .target(name: "GlanceCore"),
        .executableTarget(name: "Glance", dependencies: ["GlanceCore"]),
        .executableTarget(name: "GlanceChecks", dependencies: ["GlanceCore"], path: "Tests/GlanceCoreTests")
    ]
)
