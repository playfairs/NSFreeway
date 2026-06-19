// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "NSFreeway",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "NSFreeway",
            targets: ["NSFreeway"]
        )
    ],
    targets: [
        .executableTarget(
            name: "NSFreeway"
        )
    ]
)