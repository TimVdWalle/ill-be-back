// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "IllBeBackKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "IllBeBackKit", targets: ["IllBeBackKit"]),
    ],
    targets: [
        .target(name: "IllBeBackKit"),
        .testTarget(
            name: "IllBeBackKitTests",
            dependencies: ["IllBeBackKit"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
