// swift-tools-version: 6.4
import PackageDescription

// Converts the Ciqual XML export into the embedded `ciqual.sqlite` (see
// docs/nutrition-data-analysis.md). Run by hand when a new Ciqual edition is published; the
// generated file is committed, never rebuilt at app build time.
let package = Package(
    name: "BuildReferenceDB",
    platforms: [.macOS(.v27)],
    products: [.executable(name: "build-reference-db", targets: ["BuildReferenceDB"])],
    dependencies: [
        .package(path: "../../Packages/Domain"),
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.12.0"),
    ],
    targets: [
        .target(
            name: "ReferenceBuilder",
            dependencies: [
                .product(name: "Domain", package: "Domain"),
                .product(name: "GRDB", package: "GRDB.swift"),
            ]
        ),
        .executableTarget(name: "BuildReferenceDB", dependencies: ["ReferenceBuilder"]),
        .testTarget(name: "ReferenceBuilderTests", dependencies: ["ReferenceBuilder"]),
    ]
)
