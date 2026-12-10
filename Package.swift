// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

//
//  Package.swift
//  Ventus core package
//
//  Created by Javier Fuchs on 07/26/26.
//  Copyright © 2026 Mobile Patagonia. All rights reserved.
//

import PackageDescription

let package = Package(
    name: "VentusCore",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v26),
        .macOS(.v26),
        .tvOS(.v26),
        .visionOS(.v26),
        .watchOS(.v26)
    ], products: [
        .library(
            name: "Ventus",
            targets: ["Ventus"]),
    ],
    dependencies: [
        .package(url: "https://github.com/airbnb/lottie-spm.git", from: "4.6.1"),
        .package(url: "https://github.com/heirloomlogic/AstronomyKit.git", from: "1.0.0"),
    ],
    targets: [
        .target(
            name: "VentusGraph",
            path: "Sources/VentusGraph"),
        .target(
            name: "Ventus",
            dependencies: [
                "VentusGraph",
                .product(
                    name: "Lottie",
                    package: "lottie-spm",
                    condition: .when(platforms: [.iOS, .tvOS, .visionOS])
                ),
                .product(name: "AstronomyKit", package: "AstronomyKit"),
            ],
            path: "Sources/Ventus",
            resources: [.process("Resources")]),
        .testTarget(
            name: "VentusTests",
            dependencies: ["Ventus"],
            path: "Tests/VentusTests"),
    ]
)
