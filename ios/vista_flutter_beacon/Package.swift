// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "vista_flutter_beacon",
    platforms: [
        .iOS("13.0"),
    ],
    products: [
        .library(
            name: "vista-flutter-beacon",
            targets: ["vista_flutter_beacon"]
        ),
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
    ],
    targets: [
        .target(
            name: "vista_flutter_beacon",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
            ],
            path: "Sources/vista_flutter_beacon",
            resources: [
                .process("PrivacyInfo.xcprivacy"),
            ],
            cSettings: [
                .headerSearchPath("include/vista_flutter_beacon"),
            ]
        ),
    ]
)
