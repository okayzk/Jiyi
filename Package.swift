// swift-tools-version: 5.9
// Modified by Targo contributors.

import PackageDescription
import Foundation

// The package and executable track the English product name, not the stable pinyin identity.
let identity = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("app.env")
let nameLine = try String(contentsOf: identity, encoding: .utf8).split(separator: "\n").first { $0.hasPrefix("NAME=\"") }!
let productName = String(nameLine.dropFirst(6).dropLast())

let package = Package(
    name: productName,
    platforms: [
        .macOS("15.0")
    ],
    products: [
        .executable(name: productName, targets: [productName])
    ],
    dependencies: [
        // The app's one dependency: it installs updates. Keep this version equal to
        // SPARKLE_VERSION in Scripts/sparkle.sh, whose tools sign the appcast;
        // Scripts/build.sh refuses a mismatch.
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1")
    ],
    targets: [
        .executableTarget(
            name: productName,
            dependencies: [
                .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "Sources/Jiyi"
        )
    ]
)
