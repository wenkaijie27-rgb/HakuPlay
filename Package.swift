// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Playfolio",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(name: "HakuCore", targets: ["HakuCore"]),
        .library(name: "HakuWebRuntime", targets: ["HakuWebRuntime"]),
        .library(name: "HakuOCR", targets: ["HakuOCR"]),
        .executable(name: "Playfolio", targets: ["HakuPlay"])
    ],
    targets: [
        .target(
            name: "HakuCore",
            path: "Sources/HakuCore",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("IOKit"),
                .linkedFramework("Metal"),
                .linkedFramework("MetalFX"),
                .linkedFramework("Network")
            ]
        ),
        .target(
            name: "HakuWebRuntime",
            dependencies: ["HakuCore"],
            path: "Sources/HakuWebRuntime",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("WebKit")
            ]
        ),
        .target(
            name: "HakuOCR",
            dependencies: ["HakuCore"],
            path: "Sources/HakuOCR",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Vision"),
                .linkedFramework("ScreenCaptureKit")
            ]
        ),
        .executableTarget(
            name: "HakuPlay",
            dependencies: ["HakuCore", "HakuWebRuntime", "HakuOCR"],
            path: "Sources/HakuPlay",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI")
            ]
        ),
        .testTarget(
            name: "HakuCoreTests",
            dependencies: ["HakuCore", "HakuWebRuntime"],
            path: "Tests/HakuCoreTests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
