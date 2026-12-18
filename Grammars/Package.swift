// swift-tools-version: 5.9
// Erzeugt von scripts/vendor_grammars.py – nicht von Hand ändern.
import PackageDescription

let package = Package(
    name: "Grammars",
    platforms: [.macOS(.v14)],
    products: [.library(name: "TreeSitterGrammars", targets: ["TreeSitterSwift", "TreeSitterJavaScript", "TreeSitterPython", "TreeSitterJSON", "TreeSitterCSS", "TreeSitterHTML", "TreeSitterBash", "TreeSitterGo", "TreeSitterRust", "TreeSitterJava", "TreeSitterC", "TreeSitterYAML", "TreeSitterTOML", "TreeSitterTypeScript"])],
    targets: [
        .target(
            name: "TreeSitterSwift",
            path: "Sources/TreeSitterSwift",
            sources: ["src/parser.c", "src/scanner.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterJavaScript",
            path: "Sources/TreeSitterJavaScript",
            sources: ["src/parser.c", "src/scanner.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterPython",
            path: "Sources/TreeSitterPython",
            sources: ["src/parser.c", "src/scanner.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterJSON",
            path: "Sources/TreeSitterJSON",
            sources: ["src/parser.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterCSS",
            path: "Sources/TreeSitterCSS",
            sources: ["src/parser.c", "src/scanner.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterHTML",
            path: "Sources/TreeSitterHTML",
            sources: ["src/parser.c", "src/scanner.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterBash",
            path: "Sources/TreeSitterBash",
            sources: ["src/parser.c", "src/scanner.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterGo",
            path: "Sources/TreeSitterGo",
            sources: ["src/parser.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterRust",
            path: "Sources/TreeSitterRust",
            sources: ["src/parser.c", "src/scanner.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterJava",
            path: "Sources/TreeSitterJava",
            sources: ["src/parser.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterC",
            path: "Sources/TreeSitterC",
            sources: ["src/parser.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterYAML",
            path: "Sources/TreeSitterYAML",
            sources: ["src/parser.c", "src/scanner.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterTOML",
            path: "Sources/TreeSitterTOML",
            sources: ["src/parser.c", "src/scanner.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        ),
        .target(
            name: "TreeSitterTypeScript",
            path: "Sources/TreeSitterTypeScript",
            sources: ["typescript/src/parser.c", "typescript/src/scanner.c", "tsx/src/parser.c", "tsx/src/scanner.c"],
            publicHeadersPath: "include",
            cSettings: [.headerSearchPath("typescript/src"), .headerSearchPath("tsx/src"), .unsafeFlags(["-w"])]
        ),
    ],
    cLanguageStandard: .c11
)
