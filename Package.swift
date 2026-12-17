// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Nucleon",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Nucleon",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
