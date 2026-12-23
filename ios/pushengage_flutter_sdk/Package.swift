// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

// Swift Package Manager manifest for the plugin, its only iOS build. From
// 1.2.0 the plugin and the native iOS SDK ship through Swift Package Manager
// only (CocoaPods trunk is read-only from December 2, 2026): iOS needs Flutter
// 3.41 or later with Swift Package Manager on (the default from Flutter 3.44).
// ../pushengage_flutter_sdk.podspec is a stub that keeps Android builds working
// when it is off and stops `pod install` with the fix.
let pushEngageIOSSDKVersion: Version = "1.3.0"

let package = Package(
    name: "pushengage_flutter_sdk",
    platforms: [
        // Same floor as the PushEngage iOS SDK.
        .iOS("15.0")
    ],
    products: [
        .library(name: "pushengage-flutter-sdk", targets: ["pushengage_flutter_sdk"])
    ],
    dependencies: [
        .package(
            url: "https://github.com/awesomemotive/pushengage-ios-sdk.git",
            exact: pushEngageIOSSDKVersion),
        // Provided by Flutter 3.41 and later.
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
    ],
    targets: [
        .target(
            name: "pushengage_flutter_sdk",
            dependencies: [
                .product(name: "PushEngage", package: "pushengage-ios-sdk"),
                .product(name: "FlutterFramework", package: "FlutterFramework"),
            ]
        )
    ]
)
