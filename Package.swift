// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.

import PackageDescription

let package = Package(
    name: "PlotSwift",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
        .visionOS(.v1),
        .watchOS(.v8),
        .tvOS(.v15)
    ],
    products: [
        .library(
            name: "PlotSwift",
            targets: ["PlotSwift"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-docc-plugin", from: "1.0.0"),
    ],
    targets: [
        .target(
            name: "PlotSwift",
            path: "Sources/PlotSwift"
        ),
        .testTarget(
            name: "PlotSwiftTests",
            dependencies: ["PlotSwift"]
        ),
    ]
)
