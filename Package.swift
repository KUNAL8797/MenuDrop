// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MenuDrop",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "MenuDrop", targets: ["MenuDrop"])
    ],
    targets: [
        .executableTarget(
            name: "MenuDrop",
            path: "Sources/MenuDrop",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
