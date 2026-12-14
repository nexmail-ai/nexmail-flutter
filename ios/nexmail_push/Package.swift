// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "nexmail_push",
    platforms: [.iOS("15.0")],
    products: [.library(name: "nexmail-push", targets: ["nexmail_push"])],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(url: "https://github.com/nexmail-ai/nexmail-ios.git", from: "0.1.0"),
    ],
    targets: [
        .target(
            name: "nexmail_push",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "NexmailPush", package: "nexmail-ios"),
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
