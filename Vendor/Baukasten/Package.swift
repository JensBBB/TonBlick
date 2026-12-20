// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Baukasten",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Baukasten", targets: ["Baukasten"]),
    ],
    targets: [
        // Gemeinsame Bausteine der Oberfläche (StyleGuide), wird beim Bauen fest in jede App eingebaut
        .target(name: "Baukasten", swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
