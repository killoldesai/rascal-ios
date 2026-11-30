// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "RascalPlanner",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "RascalPlanner", targets: ["RascalPlanner"])],
    targets: [
        .target(name: "RascalPlanner"),
        .testTarget(
            name: "RascalPlannerTests",
            dependencies: ["RascalPlanner"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
