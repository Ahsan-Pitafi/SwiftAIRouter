// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "SwiftAIRouter",
    platforms: [
        .iOS(.v15),
        .macOS(.v12)
    ],
    products: [
        .library(
            name: "SwiftAIRouter",
            targets: ["SwiftAIRouter"]
        )
    ],
    targets: [
        .target(
            name: "SwiftAIRouter"
        ),
        .testTarget(
            name: "SwiftAIRouterTests",
            dependencies: ["SwiftAIRouter"]
        )
    ]
)
