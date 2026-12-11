// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "XDRBoost",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(
            name: "XDRBoost",
            path: "Sources/XDRBoost",
            swiftSettings: [.swiftLanguageMode(.v5)],
            linkerSettings: [
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement"),
            ]
        )
    ]
)
