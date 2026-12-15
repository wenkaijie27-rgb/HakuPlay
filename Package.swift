// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "HakuPlay",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(name: "HakuCore", targets: ["HakuCore"]),
        .library(name: "HakuWebRuntime", targets: ["HakuWebRuntime"]),
        .library(name: "HakuOCR", targets: ["HakuOCR"]),
        .library(name: "HakuUpscaler", targets: ["HakuUpscaler"]),
        .executable(name: "HakuPlay", targets: ["HakuPlay"])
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
                .linkedFramework("IOKit")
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
        .target(
            name: "HakuUpscaler",
            dependencies: ["HakuCore"],
            path: "Sources/HakuUpscaler",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("MetalFX"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("CoreVideo")
            ]
        ),
        .executableTarget(
            name: "HakuPlay",
            dependencies: ["HakuCore", "HakuWebRuntime", "HakuOCR", "HakuUpscaler"],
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
            dependencies: ["HakuCore"],
            path: "Tests/HakuCoreTests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
