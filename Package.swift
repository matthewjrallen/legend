// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Legend",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Legend", targets: ["Legend"])],
    targets: [
        .executableTarget(name: "Legend"),
        .testTarget(name: "LegendTests", dependencies: ["Legend"])
    ],
    swiftLanguageModes: [.v5]
)
