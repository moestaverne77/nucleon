// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Nucleon",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/tree-sitter/swift-tree-sitter", from: "0.9.0"),
        .package(path: "Grammars"),
    ],
    targets: [
        .executableTarget(
            name: "Nucleon",
            dependencies: [
                .product(name: "SwiftTreeSitter", package: "swift-tree-sitter"),
                .product(name: "TreeSitterGrammars", package: "Grammars"),
            ],
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
