// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "TonBlick",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "TonBlick", targets: ["TonBlickApp"]),
    ],
    dependencies: [
        // Gemeinsame Bausteine der Oberfläche (StyleGuide)
        .package(path: "../Baukasten"),
    ],
    targets: [
        // Die App (SwiftUI, nur Menüleiste); Bundle bauen mit ./build.sh
        .executableTarget(name: "TonBlickApp", dependencies: [.product(name: "Baukasten", package: "Baukasten")],
                          path: "Sources/TonBlickApp", swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
