// swift-tools-version: 6.4
import PackageDescription

// Apple Health, read only: the only module that imports HealthKit. It returns Domain value types
// (`HealthRepository`); the app never sees a HealthKit type. Design: tasks/roadmap-v1.1.md (1.1).
let package = Package(
    name: "Health",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [.library(name: "Health", targets: ["Health"])],
    dependencies: [
        .package(path: "../Domain"),
    ],
    targets: [
        .target(
            name: "Health",
            dependencies: [.product(name: "Domain", package: "Domain")]
        ),
        .testTarget(name: "HealthTests", dependencies: ["Health"]),
    ]
)
