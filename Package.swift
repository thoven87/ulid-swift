// swift-tools-version: 6.1
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "ulid-swift",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "ULID",
            targets: ["ULID"]
        )
    ],
    targets: [
        .target(
            name: "ULID",
            dependencies: [],
        ),
        .testTarget(
            name: "ULIDTests",
            dependencies: ["ULID"],
        ),
    ]
)
