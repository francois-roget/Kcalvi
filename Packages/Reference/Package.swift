// swift-tools-version: 6.4
import PackageDescription

// Read-only reference food database (Ciqual) and its search. Never opened by the module that
// owns the user data: see docs/nutrition-data-analysis.md.
let package = Package(
    name: "Reference",
    platforms: [.iOS(.v27), .macOS(.v27)],
    products: [.library(name: "Reference", targets: ["Reference"])],
    dependencies: [
        .package(path: "../Domain"),
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.12.0"),
    ],
    targets: [
        .target(
            name: "Reference",
            dependencies: [
                .product(name: "Domain", package: "Domain"),
                .product(name: "GRDB", package: "GRDB.swift"),
            ],
            resources: [.copy("Resources/ciqual.sqlite")]
        ),
        .testTarget(name: "ReferenceTests", dependencies: ["Reference"]),
    ]
)
