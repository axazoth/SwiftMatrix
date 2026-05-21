// swift-tools-version:5.9
//
// Package manifest for MatrixCore — the platform-neutral rendering core
// shared by the macOS app, the macOS .saver bundle, and the iOS/tvOS apps.
//
// MatrixCore depends only on Foundation and CoreGraphics and is carried into
// each app target via this local SPM package (referenced from project.yml).
//
// Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import PackageDescription

let package = Package(
    name: "MatrixCore",
    platforms: [
        .macOS(.v12),
        .iOS(.v15),
        .tvOS(.v15),
    ],
    products: [
        .library(name: "MatrixCore", targets: ["MatrixCore"]),
    ],
    targets: [
        .target(
            name: "MatrixCore",
            resources: [
                .process("Resources"),
            ]
        ),
        .testTarget(
            name: "MatrixCoreTests",
            dependencies: ["MatrixCore"]
        ),
    ]
)
