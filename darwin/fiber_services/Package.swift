// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "fiber_services",
    platforms: [
        .iOS("13.0"),
        .macOS("10.15"),
    ],
    products: [
        .library(name: "fiber-services", targets: ["fiber_services"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "fiber_services",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ],
            linkerSettings: [
                .linkedFramework("UserNotifications", .when(platforms: [.iOS])),
                .linkedFramework("LocalAuthentication", .when(platforms: [.iOS])),
                .linkedFramework("CoreHaptics", .when(platforms: [.iOS])),
                .linkedFramework("BackgroundTasks", .when(platforms: [.iOS])),
            ]
        )
    ]
)
